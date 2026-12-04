module uart_tx (
    input  wire       PCLK,
    input  wire       PRESETn,
    input  wire       tx_en,
    input  wire       tick_16x,
    input  wire [7:0] tx_fifo_rdata,
    input  wire       tx_empty,
    output reg        tx_fifo_rd_en,
    output reg        uart_tx
);
    localparam [1:0] IDLE  = 2'b00,
                     START = 2'b01,
                     DATA  = 2'b10,
                     STOP  = 2'b11;

    reg [1:0] state;
    reg [3:0] tick_cnt;
    reg [2:0] bit_cnt;
    reg [7:0] shift_reg;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            state         <= IDLE;
            tick_cnt      <= 4'd0;
            bit_cnt       <= 3'd0;
            shift_reg     <= 8'd0;
            tx_fifo_rd_en <= 1'b0;
            uart_tx       <= 1'b1;
        end else begin
            tx_fifo_rd_en <= 1'b0;

            case (state)
                IDLE: begin
                    uart_tx <= 1'b1;
                    if (tx_en && !tx_empty) begin
                        shift_reg     <= tx_fifo_rdata;
                        tx_fifo_rd_en <= 1'b1;
                        tick_cnt      <= 4'd0;
                        state         <= START;
                    end
                end

                START: begin
                    uart_tx <= 1'b0;
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            bit_cnt  <= 3'd0;
                            state    <= DATA;
                        end else begin
                            tick_cnt <= tick_cnt + 4'd1;
                        end
                    end
                end

                DATA: begin
                    uart_tx <= shift_reg[0];
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt  <= 4'd0;
                            shift_reg <= {1'b0, shift_reg[7:1]};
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
                    uart_tx <= 1'b1;
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            state    <= IDLE;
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
