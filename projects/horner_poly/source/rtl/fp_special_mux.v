`timescale 1ns/1ps
// result select of fmul/fadd: zero -> {zero_sign, 0}, inf -> {sign, Inf}, else the
// rounded value. ovf_out = ovf_in | overflow of the rounding (only for a normal result),
// the overflow flag is sticky along the pipeline.
module fp_special_mux #(
    parameter E = 8,
    parameter M = 23
)(
    input  wire [E+M:0] value,
    input  wire         sign,
    input  wire         zero,
    input  wire         zero_sign,
    input  wire         inf,
    input  wire         ovf_round,
    input  wire         ovf_in,
    output wire [E+M:0] out,
    output wire         ovf_out
);

    assign out = zero ? {zero_sign, {(E+M){1'b0}}} :
                 inf  ? {sign, {E{1'b1}}, {M{1'b0}}} :
                        value;
    assign ovf_out = ovf_in | (ovf_round & ~zero & ~inf);

endmodule
