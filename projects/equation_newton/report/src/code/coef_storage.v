`timescale 1ns/1ps
// coefficient storage of N words (N x W flip-flops): word k <= d when we[k] (one-hot),
// all words read in parallel on c = {word N-1, ..., word 0} (they drive horner_poly)
module coef_storage #(
    parameter N = 7,
    parameter W = 32
)(
    input  wire           clk,
    input  wire           rst,
    input  wire [N-1:0]   we,
    input  wire [W-1:0]   d,
    output wire [N*W-1:0] c
);

    genvar k;
    generate
        for (k = 0; k < N; k = k + 1) begin : g_word
            dff_en_reg #(.WIDTH(W)) u_word_register (
                .clk(clk), .rst(rst), .en(we[k]), .d(d), .q(c[k*W +: W]));
        end
    endgenerate

endmodule
