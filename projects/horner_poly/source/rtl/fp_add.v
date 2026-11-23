`timescale 1ns/1ps
// floating-point adder s = p + a (RNE, flush to zero, Inf propagation), phases:
//   AS  unpack, compare magnitudes, swap (big >= small), d = e_big - e_small,
//       align small >> d into P+3 bits (guard, round, sticky)
//   AA  sum = big * 8 +- aligned small (P+4 bits incl. carry, >= 0)
//   AN  leading zero count, normalize (right 1 on carry, else left lz-1)
//   AR  round, special select (exact zero / Inf)
// with an optional pipeline cut after each phase (REG_ALIGN, REG_SUM, REG_NORM, REG_AOUT).
// A zero operand needs no special path: its significand is 0, so the other operand
// passes the adder unchanged. ovf_in/ovf_out: sticky overflow flag of the Horner chain.
module fp_add #(
    parameter E         = 8,
    parameter M         = 23,
    parameter REG_ALIGN = 1,
    parameter REG_SUM   = 1,
    parameter REG_NORM  = 0,
    parameter REG_AOUT  = 1
)(
    input  wire         clk,
    input  wire         rst,
    input  wire [E+M:0] p,
    input  wire [E+M:0] a,
    input  wire         ovf_in,
    output wire [E+M:0] s,
    output wire         ovf_out
);

    localparam P  = M + 1;              // significand width
    localparam XW = E + 2;              // signed exponent width
    localparam SW = P + 4;              // sum width: carry, significand, guard, round, sticky
    localparam CW = $clog2(SW + 1);     // leading zero count width

    // ---------------------------------------------------------------- AS
    wire          sp, sa, zp, za, ip, ia;
    wire [E-1:0]  ep, ea;
    wire [P-1:0]  sigp, siga;
    wire          lt;
    wire          s_big0, s_small0, eff_sub0, zero_sign0, inf0;
    wire [E-1:0]  e_big0, e_small0, d0;
    wire [P-1:0]  sig_big0, sig_small0;
    wire [P+2:0]  aligned0;

    fp_unpack #(.E(E), .M(M)) u_unpack_p (
        .a(p), .sign(sp), .exp(ep), .sig(sigp), .is_zero(zp), .is_inf(ip));
    fp_unpack #(.E(E), .M(M)) u_unpack_a (
        .a(a), .sign(sa), .exp(ea), .sig(siga), .is_zero(za), .is_inf(ia));
    cmp_lt #(.WIDTH(E + M)) u_magnitude_cmp (
        .a(p[E+M-1:0]), .b(a[E+M-1:0]), .lt(lt));
    mux2 #(.WIDTH(1 + E + P)) u_big_mux (
        .sel(lt), .in0({sp, ep, sigp}), .in1({sa, ea, siga}), .out({s_big0, e_big0, sig_big0}));
    mux2 #(.WIDTH(1 + E + P)) u_small_mux (
        .sel(lt), .in0({sa, ea, siga}), .in1({sp, ep, sigp}), .out({s_small0, e_small0, sig_small0}));
    fp_add_flags u_flags (
        .s_big(s_big0), .s_small(s_small0), .inf_p(ip), .inf_a(ia),
        .eff_sub(eff_sub0), .zero_sign(zero_sign0), .inf(inf0));
    addsub #(.WIDTH(E)) u_exp_diff (
        .sub(1'b1), .a(e_big0), .b(e_small0), .s(d0));
    right_shifter_sticky #(.WIDTH(P + 3), .SW(E)) u_align_shifter (
        .a({sig_small0, 3'b000}), .d(d0), .q(aligned0));

    // ---------------------------------------------------------------- cut ALIGN
    wire          s_big1, eff_sub1, zero_sign1, inf1, ovf1;
    wire [E-1:0]  e_big1;
    wire [P-1:0]  sig_big1;
    wire [P+2:0]  aligned1;

    pipeline_register #(.WIDTH(E + 5 + 2*P + 3), .ENABLE(REG_ALIGN)) u_align_register (
        .clk(clk), .rst(rst),
        .d({s_big0, e_big0, eff_sub0, zero_sign0, inf0, ovf_in, sig_big0, aligned0}),
        .q({s_big1, e_big1, eff_sub1, zero_sign1, inf1, ovf1,   sig_big1, aligned1}));

    // ---------------------------------------------------------------- AA
    wire [SW-1:0] sum1;

    addsub #(.WIDTH(SW)) u_significand_addsub (
        .sub(eff_sub1), .a({1'b0, sig_big1, 3'b000}), .b({1'b0, aligned1}), .s(sum1));

    // ---------------------------------------------------------------- cut SUM
    wire          s_big2, zero_sign2, inf2, ovf2;
    wire [E-1:0]  e_big2;
    wire [SW-1:0] sum2;

    pipeline_register #(.WIDTH(E + 4 + SW), .ENABLE(REG_SUM)) u_sum_register (
        .clk(clk), .rst(rst),
        .d({s_big1, e_big1, zero_sign1, inf1, ovf1, sum1}),
        .q({s_big2, e_big2, zero_sign2, inf2, ovf2, sum2}));

    // ---------------------------------------------------------------- AN
    wire [CW-1:0] lz2;
    wire [P+2:0]  norm2;
    wire signed [XW-1:0] exp_n2;
    wire          zero2;

    lzc #(.WIDTH(SW), .CW(CW)) u_lzc (.a(sum2), .n(lz2));
    fp_add_normalize #(.E(E), .M(M), .CW(CW)) u_normalize (
        .sum(sum2), .lz(lz2), .exp(e_big2), .norm(norm2), .exp_n(exp_n2), .zero(zero2));

    // ---------------------------------------------------------------- cut NORM
    wire          s_big3, zero3, zero_sign3, inf3, ovf3;
    wire signed [XW-1:0] exp_n3;
    wire [P+2:0]  norm3;

    pipeline_register #(.WIDTH(XW + 5 + P + 3), .ENABLE(REG_NORM)) u_norm_register (
        .clk(clk), .rst(rst),
        .d({s_big2, exp_n2, zero2, zero_sign2, inf2, ovf2, norm2}),
        .q({s_big3, exp_n3, zero3, zero_sign3, inf3, ovf3, norm3}));

    // ---------------------------------------------------------------- AR
    wire [E+M:0]  rounded, s3;
    wire          ovf_round, unf_round, ovf4;

    fp_round #(.E(E), .M(M), .LW(3)) u_round (
        .sign(s_big3), .exp(exp_n3), .sig(norm3[P+2:3]), .low(norm3[2:0]),
        .out(rounded), .overflow(ovf_round), .underflow(unf_round));
    fp_special_mux #(.E(E), .M(M)) u_special_mux (
        .value(rounded), .sign(s_big3), .zero(zero3), .zero_sign(zero_sign3), .inf(inf3),
        .ovf_round(ovf_round), .ovf_in(ovf3), .out(s3), .ovf_out(ovf4));

    // ---------------------------------------------------------------- cut AOUT
    pipeline_register #(.WIDTH(E + M + 2), .ENABLE(REG_AOUT)) u_aout_register (
        .clk(clk), .rst(rst), .d({s3, ovf4}), .q({s, ovf_out}));

    wire unused = &{1'b0, zp, za, unf_round};

endmodule
