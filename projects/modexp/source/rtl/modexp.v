`timescale 1ns/1ps
// modexp: r = b^e mod n, left-to-right square-and-multiply with an interleaved
// (shift-add) modular multiplier. Top level: instances and wires only.
// Architecture: doc/design.md. WIDTH must be a multiple of 8.
module modexp #(
    parameter WIDTH = 32
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire [7:0] din,
    output wire [7:0] dout,
    output wire       dout_valid,
    output wire       done,
    output wire       error
);

    localparam W  = WIDTH;
    localparam CW = $clog2(WIDTH);
    localparam [31:0] BIT_LAST  = W - 1;        // last bit index (step, exp)
    localparam [31:0] BYTE_LAST = W / 8 - 1;    // last byte index (load, output)

    // control signals
    wire       n_en, e_en, e_sel, y_en, b_en, r_en, p_en, p_clr, err_en;
    wire [1:0] y_sel, x_sel;
    wire [2:0] r_sel;
    wire       a_shl, sub;
    wire       step_clr, step_en, exp_clr, exp_en;

    // FSM
    wire [4:0] state;
    wire [1:0] mode;

    // status signals
    wire       byte_last, step_last, exp_last, n_lt2;
    wire       y_msb, e_msb;

    // registers
    wire [W-1:0]  n_q, e_q, y_q, b_q, r_q;
    wire [W:0]    p_q;
    wire [CW-1:0] step_q, exp_q;
    wire          err_q;

    // register inputs
    wire [W-1:0]  e_d, y_d, r_d;
    wire [W:0]    p_d;

    // modular multiplier
    wire [W-1:0]  x;
    wire [W-1:0]  addsub_b;
    wire [W:0]    a;
    wire [W+1:0]  s;
    wire [W:0]    csub;

    // shifts and constants (wiring only)
    wire [W-1:0]  n_shl8 = {n_q[W-9:0], e_q[W-1:W-8]};
    wire [W-1:0]  e_shl8 = {e_q[W-9:0], y_q[W-1:W-8]};
    wire [W-1:0]  e_shl1 = {e_q[W-2:0], 1'b0};
    wire [W-1:0]  y_shl8 = {y_q[W-9:0], din};
    wire [W-1:0]  y_shl1 = {y_q[W-2:0], 1'b0};
    wire [W-1:0]  r_shl8 = {r_q[W-9:0], 8'h00};
    wire [W:0]    p_shl1 = {p_q[W-1:0], 1'b0};
    wire [W-1:0]  zero   = {W{1'b0}};
    wire [W-1:0]  one    = {{(W-1){1'b0}}, 1'b1};

    assign y_msb      = y_q[W-1];
    assign e_msb      = e_q[W-1];
    assign dout       = r_q[W-1:W-8];
    assign error      = err_q;

    // ---------------- controller ----------------

    modexp_state_handler u_state_handler (
        .clk       (clk),
        .rst       (rst),
        .start     (start),
        .byte_last (byte_last),
        .n_lt2     (n_lt2),
        .y_msb     (y_msb),
        .step_last (step_last),
        .e_msb     (e_msb),
        .exp_last  (exp_last),
        .state     (state),
        .mode      (mode)
    );

    modexp_control_decoder u_control_decoder (
        .state      (state),
        .mode       (mode),
        .byte_last  (byte_last),
        .y_msb      (y_msb),
        .e_msb      (e_msb),
        .exp_last   (exp_last),
        .n_en       (n_en),
        .e_en       (e_en),
        .e_sel      (e_sel),
        .y_en       (y_en),
        .y_sel      (y_sel),
        .b_en       (b_en),
        .r_en       (r_en),
        .r_sel      (r_sel),
        .p_en       (p_en),
        .p_clr      (p_clr),
        .err_en     (err_en),
        .x_sel      (x_sel),
        .a_shl      (a_shl),
        .sub        (sub),
        .step_clr   (step_clr),
        .step_en    (step_en),
        .exp_clr    (exp_clr),
        .exp_en     (exp_en),
        .dout_valid (dout_valid),
        .done       (done)
    );

    // ---------------- operand registers ----------------

    dff_en_reg #(.WIDTH(W)) u_n_register (
        .clk (clk), .rst (rst), .en (n_en), .d (n_shl8), .q (n_q)
    );

    mux2 #(.WIDTH(W)) u_e_mux (
        .sel (e_sel), .in0 (e_shl8), .in1 (e_shl1), .out (e_d)
    );

    dff_en_reg #(.WIDTH(W)) u_e_register (
        .clk (clk), .rst (rst), .en (e_en), .d (e_d), .q (e_q)
    );

    mux_n #(.N(3), .WIDTH(W)) u_y_mux (
        .sel (y_sel), .in ({r_q, y_shl1, y_shl8}), .out (y_d)
    );

    dff_en_reg #(.WIDTH(W)) u_y_register (
        .clk (clk), .rst (rst), .en (y_en), .d (y_d), .q (y_q)
    );

    dff_en_reg #(.WIDTH(W)) u_b_register (
        .clk (clk), .rst (rst), .en (b_en), .d (p_q[W-1:0]), .q (b_q)
    );

    mux_n #(.N(5), .WIDTH(W)) u_r_mux (
        .sel (r_sel), .in ({one, zero, r_shl8, b_q, p_q[W-1:0]}), .out (r_d)
    );

    dff_en_reg #(.WIDTH(W)) u_r_register (
        .clk (clk), .rst (rst), .en (r_en), .d (r_d), .q (r_q)
    );

    // ---------------- modular multiplier ----------------

    mux_n #(.N(3), .WIDTH(W)) u_x_mux (
        .sel (x_sel), .in ({b_q, r_q, one}), .out (x)
    );

    mux2 #(.WIDTH(W+1)) u_a_mux (
        .sel (a_shl), .in0 (p_q), .in1 (p_shl1), .out (a)
    );

    mux2 #(.WIDTH(W)) u_b_mux (
        .sel (sub), .in0 (x), .in1 (n_q), .out (addsub_b)
    );

    addsub #(.WIDTH(W+2)) u_addsub (
        .sub (sub), .a ({1'b0, a}), .b ({2'b00, addsub_b}), .s (s)
    );

    // negative difference: keep A (conditional subtraction); in add mode s < 2^(W+1)
    mux2 #(.WIDTH(W+1)) u_csub_mux (
        .sel (s[W+1]), .in0 (s[W:0]), .in1 (a), .out (csub)
    );

    mux2 #(.WIDTH(W+1)) u_p_mux (
        .sel (p_clr), .in0 (csub), .in1 ({1'b0, zero}), .out (p_d)
    );

    dff_en_reg #(.WIDTH(W+1)) u_p_register (
        .clk (clk), .rst (rst), .en (p_en), .d (p_d), .q (p_q)
    );

    // ---------------- counters, comparators, error flag ----------------

    counter #(.WIDTH(CW)) u_step_counter (
        .clk (clk), .rst (rst), .clr (step_clr), .en (step_en), .q (step_q)
    );

    eq_const #(.WIDTH(CW), .VALUE(BIT_LAST[CW-1:0])) u_step_last_cmp (
        .a (step_q), .eq (step_last)
    );

    eq_const #(.WIDTH(CW), .VALUE(BYTE_LAST[CW-1:0])) u_byte_last_cmp (
        .a (step_q), .eq (byte_last)
    );

    counter #(.WIDTH(CW)) u_exp_counter (
        .clk (clk), .rst (rst), .clr (exp_clr), .en (exp_en), .q (exp_q)
    );

    eq_const #(.WIDTH(CW), .VALUE(BIT_LAST[CW-1:0])) u_exp_last_cmp (
        .a (exp_q), .eq (exp_last)
    );

    eq_const #(.WIDTH(W-1), .VALUE({(W-1){1'b0}})) u_n_lt2_cmp (
        .a (n_q[W-1:1]), .eq (n_lt2)
    );

    dff_en_reg #(.WIDTH(1)) u_err_register (
        .clk (clk), .rst (rst), .en (err_en), .d (n_lt2), .q (err_q)
    );

endmodule
