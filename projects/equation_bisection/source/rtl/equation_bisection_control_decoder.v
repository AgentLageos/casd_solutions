`timescale 1ns/1ps
// control signals of equation_bisection from the state (Moore), the only exceptions
// are load and word_en in S_LOAD, gated by din_valid. Encoding as in
// equation_bisection_state_handler. chk_sel (one-hot) tells the exit encoder which
// check state is active: 0 S_CHECK, 1 S_FA_CHECK, 2 S_FB_CHECK, 3 S_MID_CHECK,
// 4 S_STEP_CHECK, 5 S_FM_CHECK.
module equation_bisection_control_decoder (
    input  wire [4:0] state,
    input  wire       din_valid,
    output reg        word_clr,
    output reg        word_en,
    output reg        inv_clr,
    output reg        load,
    output reg        a_upd,
    output reg        b_upd,
    output reg        m_en,
    output reg  [1:0] m_sel,
    output reg        x_valid,
    output reg        f1_en,
    output reg        f2_en,
    output reg        neg,
    output reg        movf_en,
    output reg        wide_en,
    output reg        iter_clr,
    output reg        iter_en,
    output reg        exit_en,
    output reg  [5:0] chk_sel,
    output reg        r_en,
    output reg        st_en,
    output reg        done,
    output reg        busy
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

    // m_sel: 0 = half(s), 1 = A, 2 = B
    localparam [1:0] M_HALF = 2'd0, M_A = 2'd1, M_B = 2'd2;

    always @(*) begin
        word_clr = 1'b0;
        word_en  = 1'b0;
        inv_clr  = 1'b0;
        load     = 1'b0;
        a_upd    = 1'b0;
        b_upd    = 1'b0;
        m_en     = 1'b0;
        m_sel    = M_HALF;
        x_valid  = 1'b0;
        f1_en    = 1'b0;
        f2_en    = 1'b0;
        neg      = 1'b0;
        movf_en  = 1'b0;
        wide_en  = 1'b0;
        iter_clr = 1'b0;
        iter_en  = 1'b0;
        exit_en  = 1'b0;
        chk_sel  = 6'b000000;
        r_en     = 1'b0;
        st_en    = 1'b0;
        done     = 1'b0;
        busy     = (state != S_IDLE);
        case (state)
            S_IDLE: begin
                word_clr = 1'b1;
                inv_clr  = 1'b1;
            end
            S_LOAD: begin
                load    = din_valid;
                word_en = din_valid;
            end
            S_CHECK: begin
                m_en     = 1'b1;
                m_sel    = M_A;
                iter_clr = 1'b1;
                exit_en  = 1'b1;
                chk_sel  = 6'b000001;
            end
            S_FA_ISSUE: begin
                x_valid = 1'b1;
                m_en    = 1'b1;
                m_sel   = M_B;
            end
            S_FB_ISSUE:   x_valid = 1'b1;
            S_FAB_WAIT:   f1_en = 1'b1;
            S_FB_CAPTURE: f2_en = 1'b1;
            S_FA_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 6'b000010;
            end
            S_FB_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 6'b000100;
            end
            S_MID_ISSUE:  neg = 1'b0;
            S_WID_ISSUE:  neg = 1'b1;
            S_ADD_WAIT:   ;                     // fp_add pipeline, no control
            S_MID_LOAD: begin
                m_en    = 1'b1;
                m_sel   = M_HALF;
                movf_en = 1'b1;
            end
            S_WID_LOAD:   wide_en = 1'b1;
            S_MID_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 6'b001000;
            end
            S_STEP_CHECK: begin
                exit_en = 1'b1;
                chk_sel = 6'b010000;
            end
            S_FM_ISSUE:   x_valid = 1'b1;
            S_FM_WAIT:    f2_en = 1'b1;
            S_FM_CHECK: begin
                iter_en = 1'b1;
                exit_en = 1'b1;
                chk_sel = 6'b100000;
            end
            S_UPDATE_A:   a_upd = 1'b1;
            S_UPDATE_B:   b_upd = 1'b1;
            S_RESULT: begin
                r_en  = 1'b1;
                st_en = 1'b1;
            end
            S_DONE:       done = 1'b1;
            default: ;
        endcase
    end

endmodule
