module uart_rx (
    input  wire       PCLK,
    input  wire       PRESETn,
    input  wire       rx_en,
    input  wire       tick_16x,
    input  wire       uart_rx,
    input  wire       rx_full,
    output reg  [7:0] rx_fifo_wdata,
    output reg        rx_fifo_wr_en
);
    localparam [1:0] IDLE  = 2'b00,
                     START = 2'b01,
                     DATA  = 2'b10,
                     STOP  = 2'b11;

    reg [1:0] state;
    reg [3:0] tick_cnt;
    reg [2:0] bit_cnt;
    reg [7:0] shift_reg;

    // 2-FF Synchronizer to prevent metastability on async uart_rx input
    reg rx_sync1, rx_sync2;
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
        end else begin
            rx_sync1 <= uart_rx;
            rx_sync2 <= rx_sync1;
        end
    end

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            state         <= IDLE;
            tick_cnt      <= 4'd0;
            bit_cnt       <= 3'd0;
            shift_reg     <= 8'd0;
            rx_fifo_wdata <= 8'd0;
            rx_fifo_wr_en <= 1'b0;
        end else begin
            rx_fifo_wr_en <= 1'b0;

            case (state)
                IDLE: begin
                    if (rx_en && !rx_sync2) begin // Detect start bit falling edge
                        tick_cnt <= 4'd0;
                        state    <= START;
                    end
                end

                START: begin
                    if (tick_16x) begin
                        if (tick_cnt == 4'd7) begin // Sample at midpoint of start bit
                            if (!rx_sync2) begin
                                tick_cnt <= 4'd0;
                                bit_cnt  <= 3'd0;
                                state    <= DATA;
                            end else begin
                                state <= IDLE; // False glitch
                            end
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                DATA: begin
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt  <= 4'd0;
                            shift_reg <= {rx_sync2, shift_reg[7:1]}; // Sample LSB first
                            if (bit_cnt == 3'd7)
                                state <= STOP;
                            else
                                bit_cnt <= bit_cnt + 3'd1;
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                STOP: begin
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            if (rx_sync2 && !rx_full) begin // Valid stop bit
                                rx_fifo_wdata <= shift_reg;
                                rx_fifo_wr_en <= 1'b1;
                            end
                            state <= IDLE;
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
