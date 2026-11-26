`timescale 1ns/1ps
// FSM of equation_bisection: state register and next-state logic, 23 states, binary
// encoded. State names and transitions as in doc/design.md section 8/9; the same
// encoding is used in equation_bisection_control_decoder.
module equation_bisection_state_handler (
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire       din_valid,
    input  wire       word_last,
    input  wire       inv,
    input  wire       y_valid,
    input  wire       fa_ovf,
    input  wire       fa_zero,
    input  wire       fy_ovf,
    input  wire       fy_zero,
    input  wire       same_sign,
    input  wire       movf,
    input  wire       wide,
    input  wire       m_eq_a,
    input  wire       m_eq_b,
    input  wire       iter_max,
    output reg  [4:0] state
);

    localparam [4:0] S_IDLE       = 5'd0,
                     S_LOAD       = 5'd1,
                     S_CHECK      = 5'd2,
                     S_FA_ISSUE   = 5'd3,
                     S_FB_ISSUE   = 5'd4,
                     S_FAB_WAIT   = 5'd5,
                     S_FB_CAPTURE = 5'd6,
                     S_FA_CHECK   = 5'd7,
                     S_FB_CHECK   = 5'd8,
                     S_MID_ISSUE  = 5'd9,
                     S_WID_ISSUE  = 5'd10,
                     S_ADD_WAIT   = 5'd11,
                     S_MID_LOAD   = 5'd12,
                     S_WID_LOAD   = 5'd13,
                     S_MID_CHECK  = 5'd14,
                     S_STEP_CHECK = 5'd15,
                     S_FM_ISSUE   = 5'd16,
                     S_FM_WAIT    = 5'd17,
                     S_FM_CHECK   = 5'd18,
                     S_UPDATE_A   = 5'd19,
                     S_UPDATE_B   = 5'd20,
                     S_RESULT     = 5'd21,
                     S_DONE       = 5'd22;

    reg [4:0] next;

    always @(*) begin
        case (state)
            S_IDLE:       next = start ? S_LOAD : S_IDLE;
            S_LOAD:       next = (din_valid && word_last) ? S_CHECK : S_LOAD;
            S_CHECK:      next = inv ? S_RESULT : S_FA_ISSUE;
            S_FA_ISSUE:   next = S_FB_ISSUE;
            S_FB_ISSUE:   next = S_FAB_WAIT;
            S_FAB_WAIT:   next = y_valid ? S_FB_CAPTURE : S_FAB_WAIT;
            S_FB_CAPTURE: next = S_FA_CHECK;
            S_FA_CHECK:   next = (fa_ovf || fa_zero) ? S_RESULT : S_FB_CHECK;
            S_FB_CHECK:   next = (fy_ovf || fy_zero || same_sign) ? S_RESULT : S_MID_ISSUE;
            S_MID_ISSUE:  next = S_WID_ISSUE;
            S_WID_ISSUE:  next = S_ADD_WAIT;
            S_ADD_WAIT:   next = S_MID_LOAD;
            S_MID_LOAD:   next = S_WID_LOAD;
            S_WID_LOAD:   next = S_MID_CHECK;
            S_MID_CHECK:  next = (movf || !wide) ? S_RESULT : S_STEP_CHECK;
            S_STEP_CHECK: next = (m_eq_a || m_eq_b || iter_max) ? S_RESULT : S_FM_ISSUE;
            S_FM_ISSUE:   next = S_FM_WAIT;
            S_FM_WAIT:    next = y_valid ? S_FM_CHECK : S_FM_WAIT;
            S_FM_CHECK:   next = (fy_ovf || fy_zero) ? S_RESULT
                               : same_sign ? S_UPDATE_A : S_UPDATE_B;
            S_UPDATE_A:   next = S_MID_ISSUE;
            S_UPDATE_B:   next = S_MID_ISSUE;
            S_RESULT:     next = S_DONE;
            S_DONE:       next = S_IDLE;
            default:      next = S_IDLE;
        endcase
    end

    always @(posedge clk or negedge rst) begin
        if (!rst)
            state <= S_IDLE;
        else
            state <= next;
    end

endmodule
