`timescale 1ns/1ps
// control signals of equation_newton from the state (Moore), the only exceptions are
// load and step_en in S_LOAD, gated by din_valid. Encoding as in
// equation_newton_state_handler. chk_sel (one-hot) tells the exit encoder which check
// state is active: 0 S_CHECK, 1 S_DER_CHECK, 2 S_BOUND_CHECK, 3 S_F_CHECK,
// 4 S_DF_CHECK, 5 S_DIV_CHECK, 6 S_SUB_CHECK, 7 S_STEP_CHECK.
module equation_newton_control_decoder (
    input  wire [4:0] state,
    input  wire       din_valid,
    output reg        step_clr,
    output reg        step_en,
    output reg        inv_clr,
    output reg        load,
    output reg        x_upd,
    output reg        x_sel,
    output reg        xp_en,
    output reg        iter_clr,
    output reg        iter_en,
    output reg        dovf_clr,
    output reg        da_en,
    output reg        der,
    output reg        csel_en,
    output reg        csel_d,
    output reg        x_valid,
    output reg        f_en,
    output reg        df_en,
    output reg        rem_en,
    output reg        rem_sel,
    output reg        lt_en,
    output reg        qs_clr,
    output reg        qs_en,
    output reg        q_en,
    output reg        sf_en,
    output reg        exit_en,
    output reg  [7:0] chk_sel,
    output reg        r_en,
    output reg        st_en,
    output reg        done,
    output reg        busy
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

    always @(*) begin
        step_clr = 1'b0;
        step_en  = 1'b0;
        inv_clr  = 1'b0;
        load     = 1'b0;
        x_upd    = 1'b0;
        x_sel    = 1'b0;
        xp_en    = 1'b0;
        iter_clr = 1'b0;
        iter_en  = 1'b0;
        dovf_clr = 1'b0;
        da_en    = 1'b0;
        der      = 1'b0;
        csel_en  = 1'b0;
        csel_d   = 1'b0;
        x_valid  = 1'b0;
        f_en     = 1'b0;
        df_en    = 1'b0;
        rem_en   = 1'b0;
        rem_sel  = 1'b0;
        lt_en    = 1'b0;
        qs_clr   = 1'b0;
        qs_en    = 1'b0;
        q_en     = 1'b0;
        sf_en    = 1'b0;
        exit_en  = 1'b0;
        chk_sel  = 8'b00000000;
        r_en     = 1'b0;
        st_en    = 1'b0;
        done     = 1'b0;
        busy     = (state != S_IDLE);
        case (state)
            S_IDLE: begin
                step_clr = 1'b1;
                inv_clr  = 1'b1;
            end
            S_LOAD: begin
                load    = din_valid;
                step_en = din_valid;
                x_sel   = 1'b0;
            end
            S_CHECK: begin
                step_clr = 1'b1;
                iter_clr = 1'b1;
                xp_en    = 1'b1;
                dovf_clr = 1'b1;
                csel_en  = 1'b1;
                csel_d   = 1'b0;
                exit_en  = 1'b1;
                chk_sel  = 8'b00000001;
            end
            S_DERIV: begin
                da_en   = 1'b1;
                step_en = 1'b1;
                der     = 1'b1;
            end
            S_DER_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 8'b00000010;
            end
            S_BOUND_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 8'b00000100;
            end
            S_F_ISSUE:     x_valid = 1'b1;
            S_F_WAIT:      f_en = 1'b1;
            S_F_CHECK: begin
                csel_en = 1'b1;
                csel_d  = 1'b1;
                exit_en = 1'b1;
                chk_sel = 8'b00001000;
            end
            S_DF_ISSUE:    x_valid = 1'b1;
            S_DF_WAIT:     df_en = 1'b1;
            S_DF_CHECK: begin
                csel_en = 1'b1;
                csel_d  = 1'b0;
                exit_en = 1'b1;
                chk_sel = 8'b00010000;
            end
            S_DIV_INIT: begin
                rem_en   = 1'b1;
                rem_sel  = 1'b0;
                lt_en    = 1'b1;
                qs_clr   = 1'b1;
                step_clr = 1'b1;
            end
            S_DIV_STEP: begin
                rem_en  = 1'b1;
                rem_sel = 1'b1;
                qs_en   = 1'b1;
                step_en = 1'b1;
            end
            S_DIV_ROUND:   q_en = 1'b1;
            S_DIV_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 8'b00100000;
            end
            S_SUB_SUM:     ;                    // fp_add pipeline, no control
            S_SUB_ROUND:   ;                    // fp_add pipeline, no control
            S_SUB_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 8'b01000000;
            end
            S_UPDATE: begin
                sf_en   = 1'b1;
                xp_en   = 1'b1;
                x_upd   = 1'b1;
                x_sel   = 1'b1;
                iter_en = 1'b1;
            end
            S_STEP_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 8'b10000000;
            end
            S_RESULT: begin
                r_en  = 1'b1;
                st_en = 1'b1;
            end
            S_DONE:        done = 1'b1;
            default: ;
        endcase
    end

endmodule
