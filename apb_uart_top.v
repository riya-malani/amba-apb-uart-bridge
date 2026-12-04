module apb_uart_top #(
    parameter FIFO_DEPTH = 16
)(
    input  wire        PCLK,
    input  wire        PRESETn,

    // AMBA APB Slave Interface
    input  wire [3:0]  PADDR,
    input  wire        PSEL,
    input  wire        PENABLE,
    input  wire        PWRITE,
    input  wire [31:0] PWDATA,
    output reg  [31:0] PRDATA,
    output wire        PREADY,
    output wire        PSLVERR,

    // UART Serial Interface
    input  wire        uart_rx,
    output wire        uart_tx
);
    // Register Addresses
    localparam ADDR_CTRL     = 4'h0;
    localparam ADDR_BAUD_DIV = 4'h4;
    localparam ADDR_STATUS   = 4'h8;
    localparam ADDR_DATA     = 4'hC;

    // Control & Baud Registers
    reg        tx_en;
    reg        rx_en;
    reg [15:0] baud_div;

    // Internal FIFO & Baud Signals
    wire       tick_16x;
    wire [7:0] tx_fifo_rdata;
    wire       tx_fifo_rd_en;
    wire       tx_full;
    wire       tx_empty;

    wire [7:0] rx_fifo_wdata;
    wire       rx_fifo_wr_en;
    wire [7:0] rx_fifo_rdata;
    wire       rx_full;
    wire       rx_empty;

    // APB Handshaking
    assign PREADY  = 1'b1; // Zero wait-state slave
    assign PSLVERR = 1'b0;

    wire apb_write = PSEL && PENABLE && PWRITE && PREADY;
    wire apb_read  = PSEL && PENABLE && !PWRITE && PREADY;

    wire tx_fifo_wr_en = apb_write && (PADDR == ADDR_DATA);
    wire rx_fifo_rd_en = apb_read  && (PADDR == ADDR_DATA);

    // APB Register Write Logic
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            tx_en    <= 1'b0;
            rx_en    <= 1'b0;
            baud_div <= 16'd26; // Default for 50MHz PCLK, 115200 baud
        end else if (apb_write) begin
            case (PADDR)
                ADDR_CTRL: begin
                    tx_en <= PWDATA[0];
                    rx_en <= PWDATA[1];
                end
                ADDR_BAUD_DIV: begin
                    baud_div <= PWDATA[15:0];
                end
                default: ;
            endcase
        end
    end

    // APB Register Read Logic
    always @(*) begin
        case (PADDR)
            ADDR_CTRL:     PRDATA = {30'd0, rx_en, tx_en};
            ADDR_BAUD_DIV: PRDATA = {16'd0, baud_div};
            ADDR_STATUS:   PRDATA = {28'd0, rx_empty, rx_full, tx_empty, tx_full};
            ADDR_DATA:     PRDATA = {24'd0, rx_fifo_rdata};
            default:       PRDATA = 32'd0;
        endcase
    end

    // Sub-module Instantiations
    baud_gen u_baud_gen (
        .PCLK     (PCLK),
        .PRESETn  (PRESETn),
        .enable   (tx_en | rx_en),
        .baud_div (baud_div),
        .tick_16x (tick_16x)
    );

    sync_fifo #(.DATA_WIDTH(8), .FIFO_DEPTH(FIFO_DEPTH)) u_tx_fifo (
        .clk   (PCLK),
        .rst_n (PRESETn),
        .wr_en (tx_fifo_wr_en),
        .rd_en (tx_fifo_rd_en),
        .wdata (PWDATA[7:0]),
        .rdata (tx_fifo_rdata),
        .full  (tx_full),
        .empty (tx_empty)
    );

    uart_tx u_uart_tx (
        .PCLK          (PCLK),
        .PRESETn       (PRESETn),
        .tx_en         (tx_en),
        .tick_16x      (tick_16x),
        .tx_fifo_rdata (tx_fifo_rdata),
        .tx_empty      (tx_empty),
        .tx_fifo_rd_en (tx_fifo_rd_en),
        .uart_tx       (uart_tx)
    );

    uart_rx u_uart_rx (
        .PCLK          (PCLK),
        .PRESETn       (PRESETn),
        .rx_en         (rx_en),
        .tick_16x      (tick_16x),
        .uart_rx       (uart_rx),
        .rx_full       (rx_full),
        .rx_fifo_wdata (rx_fifo_wdata),
        .rx_fifo_wr_en (rx_fifo_wr_en)
    );

    sync_fifo #(.DATA_WIDTH(8), .FIFO_DEPTH(FIFO_DEPTH)) u_rx_fifo (
        .clk   (PCLK),
        .rst_n (PRESETn),
        .wr_en (rx_fifo_wr_en),
        .rd_en (rx_fifo_rd_en),
        .wdata (rx_fifo_wdata),
        .rdata (rx_fifo_rdata),
        .full  (rx_full),
        .empty (rx_empty)
    );
endmodule
