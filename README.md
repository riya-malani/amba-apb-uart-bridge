module baud_gen (
    input  wire        PCLK,
    input  wire        PRESETn,
    input  wire        enable,
    input  wire [15:0] baud_div,
    output reg         tick_16x
);
    reg [15:0] counter;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            counter  <= 16'd0;
            tick_16x <= 1'b0;
        end else if (!enable) begin
            counter  <= 16'd0;
            tick_16x <= 1'b0;
        end else begin
            if (counter >= baud_div) begin
                counter  <= 16'd0;
                tick_16x <= 1'b1;
            end else begin
                counter  <= counter + 16'd1;
                tick_16x <= 1'b0;
            end
        end
    end
endmodule
