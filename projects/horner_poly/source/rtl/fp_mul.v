`timescale 1ns/1ps
// floating-point multiplier p = a * x (RNE, flush to zero, Inf propagation), phases:
//   MP  unpack, sign/exponent, two partial products sig_a * sig_x[lo], sig_a * sig_x[hi]
//   MS  product = pp_hi * 2^LO + pp_lo
//   MR  normalize, round, special select (zero / Inf)
// with an optional pipeline cut after each phase (REG_PP, REG_PROD, REG_MOUT).
// ovf_in/ovf_out: sticky overflow flag of the Horner chain, delayed like the data.
module fp_mul #(
    parameter E        = 8,
    parameter M        = 23,
    parameter REG_PP   = 1,
    parameter REG_PROD = 1,
    parameter REG_MOUT = 0
)(
    input  wire         clk,
    input  wire         rst,
    input  wire [E+M:0] a,
    input  wire [E+M:0] x,
    input  wire         ovf_in,
    output wire [E+M:0] p,
    output wire         ovf_out
);

    localparam P  = M + 1;              // significand width
    localparam LO = (P + 1) / 2;        // low part of sig_x
    localparam HI = P - LO;             // high part of sig_x
    localparam XW = E + 2;              // signed exponent width
    localparam CTRL = 1 + XW + 3;       // sign, exp, zero, inf, ovf

    // ---------------------------------------------------------------- MP
    wire          sa, sx, za, zx, ia, ix;
    wire [E-1:0]  ea, ex;
    wire [P-1:0]  siga, sigx;
    wire          sign0, zero0, inf0;
    wire signed [XW-1:0] exp0;
    wire [P+LO-1:0] pp_lo0;
    wire [P+HI-1:0] pp_hi0;

    fp_unpack #(.E(E), .M(M)) u_unpack_a (
        .a(a), .sign(sa), .exp(ea), .sig(siga), .is_zero(za), .is_inf(ia));
    fp_unpack #(.E(E), .M(M)) u_unpack_x (
        .a(x), .sign(sx), .exp(ex), .sig(sigx), .is_zero(zx), .is_inf(ix));
    fp_mul_sign_exp #(.E(E)) u_sign_exp (
        .sa(sa), .sx(sx), .ea(ea), .ex(ex), .za(za), .zx(zx), .ia(ia), .ix(ix),
        .sign(sign0), .exp(exp0), .zero(zero0), .inf(inf0));
    multiplier #(.WA(P), .WB(LO)) u_pp_lo_multiplier (
        .a(siga), .b(sigx[LO-1:0]), .p(pp_lo0));
    multiplier #(.WA(P), .WB(HI)) u_pp_hi_multiplier (
        .a(siga), .b(sigx[P-1:LO]), .p(pp_hi0));

    // ---------------------------------------------------------------- cut PP
    wire          sign1, zero1, inf1, ovf1;
    wire signed [XW-1:0] exp1;
    wire [P+LO-1:0] pp_lo1;
    wire [P+HI-1:0] pp_hi1;

    pipeline_register #(.WIDTH(CTRL + 2*P + LO + HI), .ENABLE(REG_PP)) u_pp_register (
        .clk(clk), .rst(rst),
        .d({sign0, exp0, zero0, inf0, ovf_in, pp_hi0, pp_lo0}),
        .q({sign1, exp1, zero1, inf1, ovf1,   pp_hi1, pp_lo1}));

    // ---------------------------------------------------------------- MS
    wire [2*P-1:0] prod1;

    adder #(.WIDTH(2*P)) u_product_adder (
        .a({pp_hi1, {LO{1'b0}}}), .b({{(P-LO){1'b0}}, pp_lo1}), .s(prod1));

    // ---------------------------------------------------------------- cut PROD
    wire          sign2, zero2, inf2, ovf2;
    wire signed [XW-1:0] exp2;
    wire [2*P-1:0] prod2;

    pipeline_register #(.WIDTH(CTRL + 2*P), .ENABLE(REG_PROD)) u_prod_register (
        .clk(clk), .rst(rst),
        .d({sign1, exp1, zero1, inf1, ovf1, prod1}),
        .q({sign2, exp2, zero2, inf2, ovf2, prod2}));

    // ---------------------------------------------------------------- MR
    wire [P-1:0]  sig_n, low_n;
    wire signed [XW-1:0] exp_n;
    wire [E+M:0]  rounded, p2;
    wire          ovf_round, unf_round, ovf3;

    fp_mul_normalize #(.E(E), .M(M)) u_normalize (
        .prod(prod2), .exp(exp2), .sig(sig_n), .low(low_n), .exp_n(exp_n));
    fp_round #(.E(E), .M(M), .LW(P)) u_round (
        .sign(sign2), .exp(exp_n), .sig(sig_n), .low(low_n),
        .out(rounded), .overflow(ovf_round), .underflow(unf_round));
    fp_special_mux #(.E(E), .M(M)) u_special_mux (
        .value(rounded), .sign(sign2), .zero(zero2), .zero_sign(sign2), .inf(inf2),
        .ovf_round(ovf_round), .ovf_in(ovf2), .out(p2), .ovf_out(ovf3));

    // ---------------------------------------------------------------- cut MOUT
    pipeline_register #(.WIDTH(E + M + 2), .ENABLE(REG_MOUT)) u_mout_register (
        .clk(clk), .rst(rst), .d({p2, ovf3}), .q({p, ovf_out}));

    wire unused = &{1'b0, unf_round};

endmodule
