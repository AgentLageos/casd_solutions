`timescale 1ns/1ps
// write enables of the input registers. During the load (load = S_LOAD & din_valid)
// word k of a0..a6, a, b, tol, max_iter goes to C[k], A, B, TOL, MI; A and B are
// also written by the interval update (a_upd, b_upd). chk_en marks the float words
// 0..9 for the Inf/NaN check (max_iter is an integer).
module load_decoder (
    input  wire       load,
    input  wire [3:0] word,
    input  wire       a_upd,
    input  wire       b_upd,
    output wire       coef_we,
    output wire       a_en,
    output wire       b_en,
    output wire       tol_en,
    output wire       mi_en,
    output wire       chk_en
);

    assign coef_we = load && (word <= 4'd6);
    assign a_en    = (load && word == 4'd7) || a_upd;
    assign b_en    = (load && word == 4'd8) || b_upd;
    assign tol_en  = load && word == 4'd9;
    assign mi_en   = load && word == 4'd10;
    assign chk_en  = load && (word <= 4'd9);

endmodule
