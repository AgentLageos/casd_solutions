`timescale 1ns/1ps
// fmul normalization: the product of two significands in [1, 2) is in [1, 4).
// prod >= 2 (MSB set): take it as is, exponent + 1; else shift left by 1.
// sig = upper P bits (hidden bit first), low = lower P bits (guard first) for rounding.
module fp_mul_normalize #(
    parameter E = 8,
    parameter M = 23
)(
    input  wire [2*M+1:0]      prod,
    input  wire signed [E+1:0] exp,
    output wire [M:0]          sig,
    output wire [M:0]          low,
    output wire signed [E+1:0] exp_n
);

    wire           msb     = prod[2*M+1];
    wire [2*M+1:0] shifted = msb ? prod : {prod[2*M:0], 1'b0};

    assign sig   = shifted[2*M+1:M+1];
    assign low   = shifted[M:0];
    assign exp_n = exp + $signed({{(E+1){1'b0}}, msb});

endmodule
