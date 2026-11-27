`timescale 1ns/1ps
// write enables of the input registers. During the load (load = S_LOAD & din_valid)
// word k of a0..a6, x0, tol, bound, max_iter goes to C[k], X, TOL, BOUND, MI; X is
// also written by the Newton update (x_upd). chk_en marks the float words 0..9 for
// the Inf/NaN check (max_iter is an integer).
module load_decoder (
    input  wire       load,
    input  wire [3:0] word,
    input  wire       x_upd,
    output wire [6:0] coef_we,
    output wire       x_en,
    output wire       tol_en,
    output wire       bound_en,
    output wire       mi_en,
    output wire       chk_en
);

    genvar k;
    generate
        for (k = 0; k < 7; k = k + 1) begin : g_coef
            assign coef_we[k] = load && (word == k);
        end
    endgenerate

    assign x_en     = (load && word == 4'd7) || x_upd;
    assign tol_en   = load && word == 4'd8;
    assign bound_en = load && word == 4'd9;
    assign mi_en    = load && word == 4'd10;
    assign chk_en   = load && (word <= 4'd9);

endmodule
