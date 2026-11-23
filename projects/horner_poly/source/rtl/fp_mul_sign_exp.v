`timescale 1ns/1ps
// fmul sign, exponent and class: sign = sa ^ sx, exp = ea + ex - BIAS (signed, E+2 bits),
// zero if one operand is zero, inf if one operand is Inf
module fp_mul_sign_exp #(
    parameter E = 8
)(
    input  wire                sa,
    input  wire                sx,
    input  wire [E-1:0]        ea,
    input  wire [E-1:0]        ex,
    input  wire                za,
    input  wire                zx,
    input  wire                ia,
    input  wire                ix,
    output wire                sign,
    output wire signed [E+1:0] exp,
    output wire                zero,
    output wire                inf
);

    localparam signed [E+1:0] BIAS = (1 << (E - 1)) - 1;

    assign sign = sa ^ sx;
    assign exp  = $signed({2'b00, ea}) + $signed({2'b00, ex}) - BIAS;
    assign zero = za | zx;
    assign inf  = ia | ix;

endmodule
