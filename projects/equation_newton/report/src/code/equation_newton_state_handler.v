`timescale 1ns/1ps
// FSM of equation_newton: state register and next-state logic, 23 states, binary
// encoded. State names and transitions as in doc/design.md section 8/9; the same
// encoding is used in equation_newton_control_decoder.
module equation_newton_state_handler (
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire       din_valid,
    input  wire       word_last,
    input  wire       inv,
    input  wire       der_last,
    input  wire       dovf,
    input  wire       diverged,
    input  wire       y_valid,
    input  wire       f_ovf,
    input  wire       f_zero,
    input  wire       iter_max,
    input  wire       df_ovf,
    input  wire       df_zero,
    input  wire       div_last,
    input  wire       q_ovf,
    input  wire       s_ovf,
    input  wire       big_step,
    input  wire       eq_x,
    input  wire       eq_xp,
    output reg  [4:0] state
);

    localparam [4:0] S_IDLE        = 5'd0,
                     S_LOAD        = 5'd1,
                     S_CHECK       = 5'd2,
                     S_DERIV       = 5'd3,
                     S_DER_CHECK   = 5'd4,
                     S_BOUND_CHECK = 5'd5,
                     S_F_ISSUE     = 5'd6,
                     S_F_WAIT      = 5'd7,
                     S_F_CHECK     = 5'd8,
                     S_DF_ISSUE    = 5'd9,
                     S_DF_WAIT     = 5'd10,
                     S_DF_CHECK    = 5'd11,
                     S_DIV_INIT    = 5'd12,
                     S_DIV_STEP    = 5'd13,
                     S_DIV_ROUND   = 5'd14,
                     S_DIV_CHECK   = 5'd15,
                     S_SUB_SUM     = 5'd16,
                     S_SUB_ROUND   = 5'd17,
                     S_SUB_CHECK   = 5'd18,
                     S_UPDATE      = 5'd19,
                     S_STEP_CHECK  = 5'd20,
                     S_RESULT      = 5'd21,
                     S_DONE        = 5'd22;

    reg [4:0] next;

    always @(*) begin
        case (state)
            S_IDLE:        next = start ? S_LOAD : S_IDLE;
            S_LOAD:        next = (din_valid && word_last) ? S_CHECK : S_LOAD;
            S_CHECK:       next = inv ? S_RESULT : S_DERIV;
            S_DERIV:       next = der_last ? S_DER_CHECK : S_DERIV;
            S_DER_CHECK:   next = dovf ? S_RESULT : S_BOUND_CHECK;
            S_BOUND_CHECK: next = diverged ? S_RESULT : S_F_ISSUE;
            S_F_ISSUE:     next = S_F_WAIT;
            S_F_WAIT:      next = y_valid ? S_F_CHECK : S_F_WAIT;
            S_F_CHECK:     next = (f_ovf || f_zero || iter_max) ? S_RESULT : S_DF_ISSUE;
            S_DF_ISSUE:    next = S_DF_WAIT;
            S_DF_WAIT:     next = y_valid ? S_DF_CHECK : S_DF_WAIT;
            S_DF_CHECK:    next = (df_ovf || df_zero) ? S_RESULT : S_DIV_INIT;
            S_DIV_INIT:    next = S_DIV_STEP;
            S_DIV_STEP:    next = div_last ? S_DIV_ROUND : S_DIV_STEP;
            S_DIV_ROUND:   next = S_DIV_CHECK;
            S_DIV_CHECK:   next = q_ovf ? S_RESULT : S_SUB_SUM;
            S_SUB_SUM:     next = S_SUB_ROUND;
            S_SUB_ROUND:   next = S_SUB_CHECK;
            S_SUB_CHECK:   next = s_ovf ? S_RESULT : S_UPDATE;
            S_UPDATE:      next = S_STEP_CHECK;
            S_STEP_CHECK:  next = (!big_step || eq_x || eq_xp) ? S_RESULT : S_BOUND_CHECK;
            S_RESULT:      next = S_DONE;
            S_DONE:        next = S_IDLE;
            default:       next = S_IDLE;
        endcase
    end

    always @(posedge clk or negedge rst) begin
        if (!rst)
            state <= S_IDLE;
        else
            state <= next;
    end

endmodule
