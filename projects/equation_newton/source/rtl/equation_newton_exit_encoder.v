`timescale 1ns/1ps
// exit code of the active check state (chk_sel one-hot, from the control decoder),
// the priority among its ends is the same as in the next-state logic. The code is
// loaded into EXIT on every visit and only used if the run ends there.
// Codes: 0 EX_CONV, 1 EX_EXACT, 2 EX_MAXITER, 3 EX_STALL, 4 EX_DERIVZERO,
// 5 EX_DIVERGED, 6 EX_INVALID, 7 EX_OVERFLOW (doc/design.md section 8).
// chk_sel: 0 S_CHECK, 1 S_DER_CHECK, 2 S_BOUND_CHECK, 3 S_F_CHECK, 4 S_DF_CHECK,
// 5 S_DIV_CHECK, 6 S_SUB_CHECK, 7 S_STEP_CHECK.
module equation_newton_exit_encoder (
    input  wire [7:0] chk_sel,
    input  wire       f_ovf,
    input  wire       f_zero,
    input  wire       df_ovf,
    input  wire       big_step,
    output reg  [2:0] exit_code
);

    localparam [2:0] EX_CONV      = 3'd0,
                     EX_EXACT     = 3'd1,
                     EX_MAXITER   = 3'd2,
                     EX_STALL     = 3'd3,
                     EX_DERIVZERO = 3'd4,
                     EX_DIVERGED  = 3'd5,
                     EX_INVALID   = 3'd6,
                     EX_OVERFLOW  = 3'd7;

    always @(*) begin
        case (chk_sel)
            8'b00000010: exit_code = EX_OVERFLOW;                                   // S_DER_CHECK
            8'b00000100: exit_code = EX_DIVERGED;                                   // S_BOUND_CHECK
            8'b00001000: exit_code = f_ovf ? EX_OVERFLOW
                                   : f_zero ? EX_EXACT : EX_MAXITER;                // S_F_CHECK
            8'b00010000: exit_code = df_ovf ? EX_OVERFLOW : EX_DERIVZERO;           // S_DF_CHECK
            8'b00100000: exit_code = EX_OVERFLOW;                                   // S_DIV_CHECK
            8'b01000000: exit_code = EX_OVERFLOW;                                   // S_SUB_CHECK
            8'b10000000: exit_code = big_step ? EX_STALL : EX_CONV;                 // S_STEP_CHECK
            default:     exit_code = EX_INVALID;                                    // S_CHECK
        endcase
    end

endmodule
