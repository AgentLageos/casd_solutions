`timescale 1ns/1ps
// exit code of the active check state (chk_sel one-hot, from the control decoder),
// the priority among its ends is the same as in the next-state logic. The code is
// loaded into EXIT on every visit and only used if the run ends there.
// Codes: 0 EX_CONV, 1 EX_EXACT_M, 2 EX_MAXITER, 3 EX_NOSIGN, 4 EX_INVALID,
// 5 EX_OVERFLOW, 6 EX_STALL, 7 EX_EXACT_A, 8 EX_EXACT_B (doc/design.md section 8).
module equation_bisection_exit_encoder (
    input  wire [5:0] chk_sel,
    input  wire       fa_ovf,
    input  wire       fy_ovf,
    input  wire       fy_zero,
    input  wire       movf,
    input  wire       m_eq_a,
    input  wire       m_eq_b,
    output reg  [3:0] exit_code
);

    localparam [3:0] EX_CONV     = 4'd0,
                     EX_EXACT_M  = 4'd1,
                     EX_MAXITER  = 4'd2,
                     EX_NOSIGN   = 4'd3,
                     EX_INVALID  = 4'd4,
                     EX_OVERFLOW = 4'd5,
                     EX_STALL    = 4'd6,
                     EX_EXACT_A  = 4'd7,
                     EX_EXACT_B  = 4'd8;

    always @(*) begin
        case (chk_sel)
            6'b000010: exit_code = fa_ovf ? EX_OVERFLOW : EX_EXACT_A;                  // S_FA_CHECK
            6'b000100: exit_code = fy_ovf ? EX_OVERFLOW
                                 : fy_zero ? EX_EXACT_B : EX_NOSIGN;                  // S_FB_CHECK
            6'b001000: exit_code = movf ? EX_OVERFLOW : EX_CONV;                      // S_MID_CHECK
            6'b010000: exit_code = (m_eq_a || m_eq_b) ? EX_STALL : EX_MAXITER;        // S_STEP_CHECK
            6'b100000: exit_code = fy_ovf ? EX_OVERFLOW : EX_EXACT_M;                 // S_FM_CHECK
            default:   exit_code = EX_INVALID;                                        // S_CHECK
        endcase
    end

endmodule
