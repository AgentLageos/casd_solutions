`timescale 1ns/1ps
// shift register for the valid bit (DEPTH >= 1): taps[i] = d delayed by i+1 cycles,
// q = taps[DEPTH-1]; all taps are visible for the busy OR
module valid_shift_register #(
    parameter DEPTH = 1
)(
    input  wire             clk,
    input  wire             rst,
    input  wire             d,
    output wire             q,
    output wire [DEPTH-1:0] taps
);

    wire [DEPTH:0] stage;
    assign stage[0] = d;

    genvar i;
    generate
        for (i = 0; i < DEPTH; i = i + 1) begin : g_stage
            dff_reg #(.WIDTH(1)) u_reg (.clk(clk), .rst(rst), .d(stage[i]), .q(stage[i+1]));
        end
    endgenerate

    assign taps = stage[DEPTH:1];
    assign q    = stage[DEPTH];

endmodule
