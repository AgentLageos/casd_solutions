`timescale 1ns/1ps
// equation_newton: root of f(x) = a6*x^6 + ... + a1*x + a0 by Newton's method,
// x_{k+1} = x_k - f(x_k) / f'(x_k), IEEE binary32. f and f' are evaluated by one
// horner_poly6 instance (../horner_poly), used alternately with the coefficients
// C0..C6 of f and D0..D5, 0 of f' (d_k = (k+1) * a_{k+1}, computed once per run).
// Top level: instances and wires only. Architecture: doc/design.md.
module equation_newton (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [31:0] din,
    input  wire        din_valid,
    output wire [31:0] root,
    output wire [7:0]  status,
    output wire [7:0]  iters,
    output wire        done,
    output wire        busy
);

    localparam E = 8;
    localparam M = 23;
    localparam W = 32;
    localparam P = M + 1;                       // significand width (hidden bit)
    localparam [W-1:0] QNAN = 32'h7fc00000;

    // ------------------------------------------------------------ control signals
    wire       step_clr, step_en, inv_clr, load, x_upd, x_sel, xp_en, iter_clr, iter_en;
    wire       dovf_clr, da_en, der, csel_en, csel_d, x_valid, f_en, df_en;
    wire       rem_en, rem_sel, lt_en, qs_clr, qs_en, q_en, sf_en, exit_en, r_en, st_en;
    wire [7:0] chk_sel;
    wire [4:0] state;

    // ------------------------------------------------------------ status signals
    wire word_last, der_last, div_last, inv, dovf, diverged, y_valid;
    wire f_ovf, f_zero, df_ovf, df_zero, iter_max, q_ovf, s_ovf;
    wire big_step, eq_x, eq_xp;                 // registered step flags (SF)

    // ------------------------------------------------------------ step counter
    wire [4:0] step;

    counter #(.WIDTH(5)) u_step_counter (
        .clk(clk), .rst(rst), .clr(step_clr), .en(step_en), .q(step));
    eq_const #(.WIDTH(5), .VALUE(10)) u_word_last_cmp (.a(step), .eq(word_last));
    eq_const #(.WIDTH(5), .VALUE(8))  u_der_last_cmp  (.a(step), .eq(der_last));
    eq_const #(.WIDTH(5), .VALUE(24)) u_div_last_cmp  (.a(step), .eq(div_last));

    // ------------------------------------------------------------ load
    wire [6:0] coef_we;
    wire       x_en, tol_en, bound_en, mi_en, chk_en, din_special;

    load_decoder u_load_decoder (
        .load(load), .word(step[3:0]), .x_upd(x_upd),
        .coef_we(coef_we), .x_en(x_en), .tol_en(tol_en), .bound_en(bound_en),
        .mi_en(mi_en), .chk_en(chk_en));
    fp_is_special #(.E(E), .M(M)) u_din_special (.a(din), .special(din_special));
    sticky_flag_register u_inv_register (
        .clk(clk), .rst(rst), .clr(inv_clr), .en(chk_en), .d(din_special), .q(inv));

    // coefficients of f
    wire [7*W-1:0] c;
    wire [W-1:0]   c0 = c[0*W +: W], c1 = c[1*W +: W], c2 = c[2*W +: W], c3 = c[3*W +: W],
                   c4 = c[4*W +: W], c5 = c[5*W +: W], c6 = c[6*W +: W];

    coef_storage #(.N(7), .W(W)) u_coef_storage (
        .clk(clk), .rst(rst), .we(coef_we), .d(din), .c(c));

    // |tol|, |bound|, max_iter
    wire [W-2:0] tol_mag, bound_mag;
    wire [7:0]   max_iter;

    dff_en_reg #(.WIDTH(W-1)) u_tol_register (
        .clk(clk), .rst(rst), .en(tol_en), .d(din[W-2:0]), .q(tol_mag));
    dff_en_reg #(.WIDTH(W-1)) u_bound_register (
        .clk(clk), .rst(rst), .en(bound_en), .d(din[W-2:0]), .q(bound_mag));
    dff_en_reg #(.WIDTH(8)) u_mi_register (
        .clk(clk), .rst(rst), .en(mi_en), .d(din[7:0]), .q(max_iter));

    // ------------------------------------------------------------ derivative coefficients
    wire [W-1:0] da_d, da, k_fp, p;
    wire [2:0]   kr;
    wire         p_ovf, d_wr;
    wire [5:0]   d_we;
    wire [6*W-1:0] d;
    wire [W-1:0] d0 = d[0*W +: W], d1 = d[1*W +: W], d2 = d[2*W +: W],
                 d3 = d[3*W +: W], d4 = d[4*W +: W], d5 = d[5*W +: W];

    mux8 #(.WIDTH(W)) u_coef_read_mux (
        .sel(step[2:0]), .in0(c1), .in1(c2), .in2(c3), .in3(c4), .in4(c5), .in5(c6),
        .in6({W{1'b0}}), .in7({W{1'b0}}), .out(da_d));
    dff_en_reg #(.WIDTH(W)) u_da_register (
        .clk(clk), .rst(rst), .en(da_en), .d(da_d), .q(da));
    dff_en_reg #(.WIDTH(3)) u_k_register (
        .clk(clk), .rst(rst), .en(da_en), .d(step[2:0]), .q(kr));
    k_rom u_k_rom (.addr(kr), .k(k_fp));
    fp_mul #(.E(E), .M(M), .REG_PP(1), .REG_PROD(1), .REG_MOUT(0)) u_fp_mul (
        .clk(clk), .rst(rst), .a(da), .x(k_fp), .ovf_in(1'b0), .p(p), .ovf_out(p_ovf));
    deriv_write_decoder u_deriv_write_decoder (
        .der(der), .step(step), .d_we(d_we), .d_wr(d_wr));
    coef_storage #(.N(6), .W(W)) u_deriv_storage (
        .clk(clk), .rst(rst), .we(d_we), .d(p), .c(d));
    sticky_flag_register u_dovf_register (
        .clk(clk), .rst(rst), .clr(dovf_clr), .en(d_wr), .d(p_ovf), .q(dovf));

    // ------------------------------------------------------------ horner coefficient select
    wire         coef_sel;
    wire [W-1:0] ha0, ha1, ha2, ha3, ha4, ha5, ha6;

    dff_en_reg #(.WIDTH(1)) u_coef_sel_register (
        .clk(clk), .rst(rst), .en(csel_en), .d(csel_d), .q(coef_sel));
    mux2 #(.WIDTH(W)) u_a0_mux (.sel(coef_sel), .in0(c0), .in1(d0), .out(ha0));
    mux2 #(.WIDTH(W)) u_a1_mux (.sel(coef_sel), .in0(c1), .in1(d1), .out(ha1));
    mux2 #(.WIDTH(W)) u_a2_mux (.sel(coef_sel), .in0(c2), .in1(d2), .out(ha2));
    mux2 #(.WIDTH(W)) u_a3_mux (.sel(coef_sel), .in0(c3), .in1(d3), .out(ha3));
    mux2 #(.WIDTH(W)) u_a4_mux (.sel(coef_sel), .in0(c4), .in1(d4), .out(ha4));
    mux2 #(.WIDTH(W)) u_a5_mux (.sel(coef_sel), .in0(c5), .in1(d5), .out(ha5));
    mux2 #(.WIDTH(W)) u_a6_mux (.sel(coef_sel), .in0(c6), .in1({W{1'b0}}), .out(ha6));

    // ------------------------------------------------------------ iterate X, XP
    wire [W-1:0] x_d, x, xp, s;

    mux2 #(.WIDTH(W)) u_x_mux (.sel(x_sel), .in0(din), .in1(s), .out(x_d));
    dff_en_reg #(.WIDTH(W)) u_x_register (
        .clk(clk), .rst(rst), .en(x_en), .d(x_d), .q(x));
    dff_en_reg #(.WIDTH(W)) u_xp_register (
        .clk(clk), .rst(rst), .en(xp_en), .d(x), .q(xp));
    cmp_lt #(.WIDTH(W-1)) u_bound_cmp (.a(bound_mag), .b(x[W-2:0]), .lt(diverged));

    // ------------------------------------------------------------ f(x), f'(x)
    wire [W-1:0] y, f, df;
    wire         y_ovf, h_invalid, h_busy;

    horner_poly u_horner (
        .clk(clk), .rst(rst), .x_valid(x_valid), .x(x),
        .a0(ha0), .a1(ha1), .a2(ha2), .a3(ha3), .a4(ha4), .a5(ha5), .a6(ha6),
        .y_valid(y_valid), .y(y), .overflow(y_ovf), .invalid(h_invalid), .busy(h_busy));
    dff_en_reg #(.WIDTH(W+1)) u_f_register (
        .clk(clk), .rst(rst), .en(f_en), .d({y_ovf, y}), .q({f_ovf, f}));
    dff_en_reg #(.WIDTH(W+1)) u_df_register (
        .clk(clk), .rst(rst), .en(df_en), .d({y_ovf, y}), .q({df_ovf, df}));
    fp_is_zero #(.E(E), .M(M)) u_f_zero  (.a(f),  .zero(f_zero));
    fp_is_zero #(.E(E), .M(M)) u_df_zero (.a(df), .zero(df_zero));

    // ------------------------------------------------------------ divider q = f / f'
    wire         sf, sd, f_is_zero, f_is_inf, df_is_zero, df_is_inf;
    wire [E-1:0] ef, ed;
    wire [P-1:0] mf, md;
    wire         lt, lt_q, q_sign, ge, sticky, q_unf;
    wire signed [E+1:0] q_exp;
    wire [P:0]   rem_init, rem_next, rem_d, rem;
    wire [P:0]   qs;
    wire [W-1:0] q_rounded, q, q_neg;
    wire         q_ovf_d;

    fp_unpack #(.E(E), .M(M)) u_f_unpack (
        .a(f), .sign(sf), .exp(ef), .sig(mf), .is_zero(f_is_zero), .is_inf(f_is_inf));
    fp_unpack #(.E(E), .M(M)) u_df_unpack (
        .a(df), .sign(sd), .exp(ed), .sig(md), .is_zero(df_is_zero), .is_inf(df_is_inf));
    cmp_lt #(.WIDTH(P)) u_sig_cmp (.a(mf), .b(md), .lt(lt));
    dff_en_reg #(.WIDTH(1)) u_lt_register (
        .clk(clk), .rst(rst), .en(lt_en), .d(lt), .q(lt_q));
    fp_div_sign_exp #(.E(E)) u_div_sign_exp (
        .sf(sf), .sd(sd), .ef(ef), .ed(ed), .lt(lt_q), .sign(q_sign), .exp(q_exp));
    mux2 #(.WIDTH(P+1)) u_rem_init_mux (
        .sel(lt), .in0({1'b0, mf}), .in1({mf, 1'b0}), .out(rem_init));
    div_step #(.W(P+1)) u_div_step (
        .rem(rem), .d(md), .ge(ge), .rem_next(rem_next));
    mux2 #(.WIDTH(P+1)) u_rem_mux (
        .sel(rem_sel), .in0(rem_init), .in1(rem_next), .out(rem_d));
    dff_en_reg #(.WIDTH(P+1)) u_rem_register (
        .clk(clk), .rst(rst), .en(rem_en), .d(rem_d), .q(rem));
    shift_register #(.WIDTH(P+1)) u_quot_register (
        .clk(clk), .rst(rst), .clr(qs_clr), .en(qs_en), .d(ge), .q(qs));
    or_reduce #(.WIDTH(P+1)) u_rem_nonzero (.a(rem), .y(sticky));
    fp_round #(.E(E), .M(M), .LW(2)) u_div_round (
        .sign(q_sign), .exp(q_exp), .sig(qs[P:1]), .low({qs[0], sticky}),
        .out(q_rounded), .overflow(q_ovf_d), .underflow(q_unf));
    dff_en_reg #(.WIDTH(W+1)) u_q_register (
        .clk(clk), .rst(rst), .en(q_en), .d({q_ovf_d, q_rounded}), .q({q_ovf, q}));

    // ------------------------------------------------------------ x - q, step checks
    fp_negate #(.W(W)) u_q_negate (.neg(1'b1), .a(q), .out(q_neg));
    fp_add #(.E(E), .M(M), .REG_ALIGN(1), .REG_SUM(1), .REG_NORM(0), .REG_AOUT(1)) u_fp_add (
        .clk(clk), .rst(rst), .p(x), .a(q_neg), .ovf_in(1'b0), .s(s), .ovf_out(s_ovf));

    wire big_step_d, eq_x_d, eq_xp_d;

    cmp_lt #(.WIDTH(W-1)) u_step_cmp (.a(tol_mag), .b(q[W-2:0]), .lt(big_step_d));
    eq_cmp #(.WIDTH(W)) u_stall_x_cmp  (.a(s), .b(x),  .eq(eq_x_d));
    eq_cmp #(.WIDTH(W)) u_stall_xp_cmp (.a(s), .b(xp), .eq(eq_xp_d));
    dff_en_reg #(.WIDTH(3)) u_step_flags_register (
        .clk(clk), .rst(rst), .en(sf_en), .d({big_step_d, eq_x_d, eq_xp_d}),
        .q({big_step, eq_x, eq_xp}));

    // ------------------------------------------------------------ iteration counter
    counter #(.WIDTH(8)) u_iter_counter (
        .clk(clk), .rst(rst), .clr(iter_clr), .en(iter_en), .q(iters));
    eq_cmp #(.WIDTH(8)) u_iter_max_cmp (.a(iters), .b(max_iter), .eq(iter_max));

    // ------------------------------------------------------------ result
    wire [2:0] exit_code, exit_q;
    wire [7:0] status_d;
    wire       r_sel;
    wire [W-1:0] r_d;

    equation_newton_exit_encoder u_exit_encoder (
        .chk_sel(chk_sel), .f_ovf(f_ovf), .f_zero(f_zero), .df_ovf(df_ovf),
        .big_step(big_step), .exit_code(exit_code));
    dff_en_reg #(.WIDTH(3)) u_exit_register (
        .clk(clk), .rst(rst), .en(exit_en), .d(exit_code), .q(exit_q));
    status_decoder u_status_decoder (
        .exit_code(exit_q), .status(status_d), .r_sel(r_sel));
    mux2 #(.WIDTH(W)) u_r_mux (.sel(r_sel), .in0(x), .in1(QNAN), .out(r_d));
    dff_en_reg #(.WIDTH(W)) u_r_register (
        .clk(clk), .rst(rst), .en(r_en), .d(r_d), .q(root));
    dff_en_reg #(.WIDTH(8)) u_st_register (
        .clk(clk), .rst(rst), .en(st_en), .d(status_d), .q(status));

    // ------------------------------------------------------------ FSM
    equation_newton_state_handler u_state_handler (
        .clk(clk), .rst(rst), .start(start), .din_valid(din_valid), .word_last(word_last),
        .inv(inv), .der_last(der_last), .dovf(dovf), .diverged(diverged), .y_valid(y_valid),
        .f_ovf(f_ovf), .f_zero(f_zero), .iter_max(iter_max), .df_ovf(df_ovf),
        .df_zero(df_zero), .div_last(div_last), .q_ovf(q_ovf), .s_ovf(s_ovf),
        .big_step(big_step), .eq_x(eq_x), .eq_xp(eq_xp), .state(state));
    equation_newton_control_decoder u_control_decoder (
        .state(state), .din_valid(din_valid),
        .step_clr(step_clr), .step_en(step_en), .inv_clr(inv_clr), .load(load),
        .x_upd(x_upd), .x_sel(x_sel), .xp_en(xp_en), .iter_clr(iter_clr), .iter_en(iter_en),
        .dovf_clr(dovf_clr), .da_en(da_en), .der(der), .csel_en(csel_en), .csel_d(csel_d),
        .x_valid(x_valid), .f_en(f_en), .df_en(df_en), .rem_en(rem_en), .rem_sel(rem_sel),
        .lt_en(lt_en), .qs_clr(qs_clr), .qs_en(qs_en), .q_en(q_en), .sf_en(sf_en),
        .exit_en(exit_en), .chk_sel(chk_sel), .r_en(r_en), .st_en(st_en), .done(done),
        .busy(busy));

    // unused outputs: horner invalid/busy (inputs are checked, the FSM tracks horner),
    // unpack flags (F, DF are finite and non-zero in the divider), rounding underflow
    // (flushed to 0 by fp_round)
    wire unused = &{1'b0, h_invalid, h_busy, f_is_zero, f_is_inf, df_is_zero, df_is_inf,
                    q_unf};

endmodule
