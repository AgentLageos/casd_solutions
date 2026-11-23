`timescale 1ns/1ps
// fadd flags: eff_sub = signs differ (subtract magnitudes), zero_sign = sign of an
// exact zero result (+0 unless both operands are negative), inf = one operand is Inf
module fp_add_flags (
    input  wire s_big,
    input  wire s_small,
    input  wire inf_p,
    input  wire inf_a,
    output wire eff_sub,
    output wire zero_sign,
    output wire inf
);

    assign eff_sub   = s_big ^ s_small;
    assign zero_sign = s_big & s_small;
    assign inf       = inf_p | inf_a;

endmodule
