`timescale 1ns/1ps
// equation_bisection: root of f(x) = a6*x^6 + ... + a1*x + a0 in [a, b] by the
// bisection method, IEEE binary32. f is evaluated by horner_poly6 (../horner_poly),
// midpoint and width by one pipelined fp_add. Load: start, then 11 words on din with
// din_valid (a0..a6, a, b, tol, max_iter); result: root, status (one-hot), iters,
// done for one cycle. Top level: instances and wires only. Architecture: doc/design.md.
module equation_bisection (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [31:0] din,
    input  wire        din_valid,
    output wire [31:0] root,
    output wire [6:0]  status,
    output wire [7:0]  iters,
    output wire        done,
    output wire        busy
);

    localparam E = 8;
    localparam M = 23;
    localparam W = 32;
    localparam [W-1:0] QNAN = 32'h7fc00000;

    // control signals (equation_bisection_control_decoder)
    wire        word_clr, word_en, inv_clr, load, a_upd, b_upd, m_en, x_valid, f1_en, f2_en;
    wire        neg, movf_en, wide_en, iter_clr, iter_en, exit_en, r_en, st_en;
    wire [1:0]  m_sel;
    wire [5:0]  chk_sel;
    wire [4:0]  state;

    // load
    wire [3:0]  word;
    wire        word_last, coef_we, a_en, b_en, tol_en, mi_en, chk_en, din_special, inv;
    wire [W-1:0] c0, c1, c2, c3, c4, c5, c6;
    wire [W-2:0] tol_q;
    wire [7:0]  mi_q;

    // interval, midpoint, width
    wire [W-1:0] a_d, b_d, a_q, b_q, a_signed, s, s_half, m_d, m_q;
    wire        s_ovf, movf, tol_lt_d, wide, m_eq_a, m_eq_b;

    // f(x)
    wire [W-1:0] y;
    wire        y_valid, y_ovf, y_zero, same_sign;
    wire [2:0]  f1_q, f2_q;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        y_invalid, horner_busy;   // unreachable / not needed (doc/design.md section 4)
    /* verilator lint_on UNUSEDSIGNAL */

    // iterations, result
    wire        iter_max;
    wire [3:0]  exit_code, exit_q;
    wire [6:0]  st_d;
    wire [1:0]  r_sel;
    wire [W-1:0] r_d;

    // ---------------------------------------------------------------- control
    equation_bisection_state_handler u_state_handler (
        .clk(clk), .rst(rst), .start(start), .din_valid(din_valid), .word_last(word_last),
        .inv(inv), .y_valid(y_valid), .fa_ovf(f1_q[2]), .fa_zero(f1_q[1]),
        .fy_ovf(f2_q[2]), .fy_zero(f2_q[1]), .same_sign(same_sign), .movf(movf), .wide(wide),
        .m_eq_a(m_eq_a), .m_eq_b(m_eq_b), .iter_max(iter_max), .state(state));

    equation_bisection_control_decoder u_control_decoder (
        .state(state), .din_valid(din_valid),
        .word_clr(word_clr), .word_en(word_en), .inv_clr(inv_clr), .load(load),
        .a_upd(a_upd), .b_upd(b_upd), .m_en(m_en), .m_sel(m_sel), .x_valid(x_valid),
        .f1_en(f1_en), .f2_en(f2_en), .neg(neg), .movf_en(movf_en), .wide_en(wide_en),
        .iter_clr(iter_clr), .iter_en(iter_en), .exit_en(exit_en), .chk_sel(chk_sel),
        .r_en(r_en), .st_en(st_en), .done(done), .busy(busy));

    equation_bisection_exit_encoder u_exit_encoder (
        .chk_sel(chk_sel), .fa_ovf(f1_q[2]), .fy_ovf(f2_q[2]), .fy_zero(f2_q[1]),
        .movf(movf), .m_eq_a(m_eq_a), .m_eq_b(m_eq_b), .exit_code(exit_code));

    // ---------------------------------------------------------------- load
    counter #(.WIDTH(4)) u_word_counter (
        .clk(clk), .rst(rst), .clr(word_clr), .en(word_en), .q(word));
    eq_const #(.WIDTH(4), .VALUE(10)) u_word_last_cmp (
        .a(word), .eq(word_last));
    load_decoder u_load_decoder (
        .load(load), .word(word), .a_upd(a_upd), .b_upd(b_upd),
        .coef_we(coef_we), .a_en(a_en), .b_en(b_en), .tol_en(tol_en), .mi_en(mi_en), .chk_en(chk_en));
    fp_is_special #(.E(E), .M(M)) u_din_special (
        .a(din), .special(din_special));
    sticky_flag_register u_inv_register (
        .clk(clk), .rst(rst), .clr(inv_clr), .en(chk_en), .d(din_special), .q(inv));
    coef_storage #(.W(W)) u_coef_storage (
        .clk(clk), .rst(rst), .we(coef_we), .waddr(word[2:0]), .d(din),
        .c0(c0), .c1(c1), .c2(c2), .c3(c3), .c4(c4), .c5(c5), .c6(c6));
    dff_en_reg #(.WIDTH(W-1)) u_tol_register (
        .clk(clk), .rst(rst), .en(tol_en), .d(din[W-2:0]), .q(tol_q));
    dff_en_reg #(.WIDTH(8)) u_mi_register (
        .clk(clk), .rst(rst), .en(mi_en), .d(din[7:0]), .q(mi_q));

    // ---------------------------------------------------------------- interval
    mux2 #(.WIDTH(W)) u_a_mux (
        .sel(a_upd), .in0(din), .in1(m_q), .out(a_d));
    dff_en_reg #(.WIDTH(W)) u_a_register (
        .clk(clk), .rst(rst), .en(a_en), .d(a_d), .q(a_q));
    mux2 #(.WIDTH(W)) u_b_mux (
        .sel(b_upd), .in0(din), .in1(m_q), .out(b_d));
    dff_en_reg #(.WIDTH(W)) u_b_register (
        .clk(clk), .rst(rst), .en(b_en), .d(b_d), .q(b_q));

    // ---------------------------------------------------------------- midpoint and width
    // s = B + A (S_MID_ISSUE) or B + (-A) (S_WID_ISSUE), 3 cycles later
    fp_negate #(.W(W)) u_a_negate (
        .neg(neg), .a(a_q), .out(a_signed));
    fp_add #(.E(E), .M(M), .REG_ALIGN(1), .REG_SUM(1), .REG_NORM(0), .REG_AOUT(1)) u_fp_add (
        .clk(clk), .rst(rst), .p(b_q), .a(a_signed), .ovf_in(1'b0),
        .s(s), .ovf_out(s_ovf));
    fp_half #(.E(E), .M(M)) u_half (
        .a(s), .out(s_half));
    mux4 #(.WIDTH(W)) u_m_mux (
        .sel(m_sel), .in0(s_half), .in1(a_q), .in2(b_q), .in3(s_half), .out(m_d));
    dff_en_reg #(.WIDTH(W)) u_m_register (
        .clk(clk), .rst(rst), .en(m_en), .d(m_d), .q(m_q));
    dff_en_reg #(.WIDTH(1)) u_movf_register (
        .clk(clk), .rst(rst), .en(movf_en), .d(s_ovf), .q(movf));
    cmp_lt #(.WIDTH(W-1)) u_width_cmp (
        .a(tol_q), .b(s[W-2:0]), .lt(tol_lt_d));
    dff_en_reg #(.WIDTH(1)) u_wide_register (
        .clk(clk), .rst(rst), .en(wide_en), .d(tol_lt_d), .q(wide));
    eq_cmp #(.WIDTH(W)) u_stall_a_cmp (
        .a(m_q), .b(a_q), .eq(m_eq_a));
    eq_cmp #(.WIDTH(W)) u_stall_b_cmp (
        .a(m_q), .b(b_q), .eq(m_eq_b));

    // ---------------------------------------------------------------- f(x)
    horner_poly u_horner (
        .clk(clk), .rst(rst), .x_valid(x_valid), .x(m_q),
        .a0(c0), .a1(c1), .a2(c2), .a3(c3), .a4(c4), .a5(c5), .a6(c6),
        .y_valid(y_valid), .y(y), .overflow(y_ovf), .invalid(y_invalid), .busy(horner_busy));
    fp_is_zero #(.E(E), .M(M)) u_y_zero (
        .a(y), .zero(y_zero));
    // F = {overflow, zero, sign}
    dff_en_reg #(.WIDTH(3)) u_f1_register (
        .clk(clk), .rst(rst), .en(f1_en), .d({y_ovf, y_zero, y[W-1]}), .q(f1_q));
    dff_en_reg #(.WIDTH(3)) u_f2_register (
        .clk(clk), .rst(rst), .en(f2_en), .d({y_ovf, y_zero, y[W-1]}), .q(f2_q));
    eq_cmp #(.WIDTH(1)) u_sign_cmp (
        .a(f1_q[0]), .b(f2_q[0]), .eq(same_sign));

    // ---------------------------------------------------------------- iterations
    counter #(.WIDTH(8)) u_iter_counter (
        .clk(clk), .rst(rst), .clr(iter_clr), .en(iter_en), .q(iters));
    eq_cmp #(.WIDTH(8)) u_iter_max_cmp (
        .a(iters), .b(mi_q), .eq(iter_max));

    // ---------------------------------------------------------------- result
    dff_en_reg #(.WIDTH(4)) u_exit_register (
        .clk(clk), .rst(rst), .en(exit_en), .d(exit_code), .q(exit_q));
    status_decoder u_status_decoder (
        .exit_code(exit_q), .status(st_d), .r_sel(r_sel));
    mux4 #(.WIDTH(W)) u_r_mux (
        .sel(r_sel), .in0(m_q), .in1(a_q), .in2(b_q), .in3(QNAN), .out(r_d));
    dff_en_reg #(.WIDTH(W)) u_r_register (
        .clk(clk), .rst(rst), .en(r_en), .d(r_d), .q(root));
    dff_en_reg #(.WIDTH(7)) u_st_register (
        .clk(clk), .rst(rst), .en(st_en), .d(st_d), .q(status));

endmodule
