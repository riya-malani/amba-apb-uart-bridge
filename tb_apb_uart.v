`timescale 1ns / 1ps

module tb_apb_uart;
    reg         PCLK;
    reg         PRESETn;
    reg  [3:0]  PADDR;
    reg         PSEL;
    reg         PENABLE;
    reg         PWRITE;
    reg  [31:0] PWDATA;
    wire [31:0] PRDATA;
    wire        PREADY;
    wire        PSLVERR;
    wire        uart_loopback;

    apb_uart_top dut (
        .PCLK    (PCLK),
        .PRESETn (PRESETn),
        .PADDR   (PADDR),
        .PSEL    (PSEL),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PWDATA  (PWDATA),
        .PRDATA  (PRDATA),
        .PREADY  (PREADY),
        .PSLVERR (PSLVERR),
        .uart_rx (uart_loopback),
        .uart_tx (uart_loopback)
    );

    // 50 MHz Clock (20ns period)
    always #10 PCLK = ~PCLK;

    // APB Write Task
    task apb_write(input [3:0] addr, input [31:0] data);
        begin
            @(posedge PCLK);
            PADDR   <= addr;
            PWDATA  <= data;
            PWRITE  <= 1'b1;
            PSEL    <= 1'b1;
            PENABLE <= 1'b0;
            @(posedge PCLK);
            PENABLE <= 1'b1;
            @(posedge PCLK);
            PSEL    <= 1'b0;
            PENABLE <= 1'b0;
            PWRITE  <= 1'b0;
        end
    endtask

    // APB Read Task
    task apb_read(input [3:0] addr, output [31:0] data);
        begin
            @(posedge PCLK);
            PADDR   <= addr;
            PWRITE  <= 1'b0;
            PSEL    <= 1'b1;
            PENABLE <= 1'b0;
            @(posedge PCLK);
            PENABLE <= 1'b1;
            #1;
            data = PRDATA;
            @(posedge PCLK);
            PSEL    <= 1'b0;
            PENABLE <= 1'b0;
        end
    endtask

    reg [31:0] status_val;
    reg [31:0] rx_data;
    reg [7:0]  test_bytes [0:3];
    integer    i;

    initial begin
        PCLK    = 0;
        PRESETn = 0;
        PADDR   = 0;
        PSEL    = 0;
        PENABLE = 0;
        PWRITE  = 0;
        PWDATA  = 0;

        test_bytes[0] = 8'hA5;
        test_bytes[1] = 8'h3C;
        test_bytes[2] = 8'h55;
        test_bytes[3] = 8'hF0;

        #50 PRESETn = 1;

        // 1. Configure fast baud divisor for quick simulation (baud_div = 2)
        apb_write(4'h4, 32'd2);
        // 2. Enable TX and RX (CTRL = 0x3)
        apb_write(4'h0, 32'h3);

        // 3. Burst write 4 bytes into TX FIFO
        for (i = 0; i < 4; i = i + 1) begin
            apb_write(4'hC, {24'd0, test_bytes[i]});
            $display("[TX] Sent Byte: 0x%0h", test_bytes[i]);
        end

        // 4. Wait for serial transmission and check RX FIFO
        for (i = 0; i < 4; i = i + 1) begin
            // Poll STATUS register until rx_empty (bit 3) is 0
            apb_read(4'h8, status_val);
            while (status_val[3] == 1'b1) begin
                #200;
                apb_read(4'h8, status_val);
            end
            apb_read(4'hC, rx_data);
            if (rx_data[7:0] === test_bytes[i])
                $display("[PASS] Received Byte: 0x%0h", rx_data[7:0]);
            else
                $display("[FAIL] Expected: 0x%0h, Got: 0x%0h", test_bytes[i], rx_data[7:0]);
        end

        #200;
        $finish;
    end
endmodule
