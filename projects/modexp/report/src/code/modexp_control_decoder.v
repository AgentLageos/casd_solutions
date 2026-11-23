`timescale 1ns/1ps
// control decoder of modexp: state (+ mode, status) -> datapath control signals,
// one row of the RT table in doc/design.md section 8 per case item.
// State codes must match modexp_state_handler.
module modexp_control_decoder (
    input  wire [4:0] state,
    input  wire [1:0] mode,
    input  wire       byte_last,
    input  wire       y_msb,
    input  wire       e_msb,
    input  wire       exp_last,
    // registers
    output reg        n_en,
    output reg        e_en,
    output reg        e_sel,        // 0: load chain (<<8), 1: shift left 1
    output reg        y_en,
    output reg  [1:0] y_sel,        // 0: load chain (<<8, din), 1: shift left 1, 2: R
    output reg        b_en,
    output reg        r_en,
    output reg  [2:0] r_sel,        // 0: P, 1: B, 2: R<<8, 3: 0, 4: 1
    output reg        p_en,
    output reg        p_clr,
    output reg        err_en,
    // modular multiplier
    output wire [1:0] x_sel,        // 0: 1, 1: R, 2: B (= mode)
    output reg        a_shl,        // adder operand A = 2P
    output reg        sub,          // adder subtracts N
    // counters
    output reg        step_clr,
    output reg        step_en,
    output reg        exp_clr,
    output reg        exp_en,
    // outputs
    output reg        dout_valid,
    output reg        done
);

    localparam [4:0] S_IDLE     = 5'd0,
                     S_LOAD_N   = 5'd1,
                     S_LOAD_E   = 5'd2,
                     S_LOAD_B   = 5'd3,
                     S_CHECK    = 5'd4,
                     S_ERROR    = 5'd5,
                     S_RED_INIT = 5'd6,
                     S_MM_DBL   = 5'd7,
                     S_MM_ADD   = 5'd8,
                     S_MM_SUB   = 5'd9,
                     S_RED_DONE = 5'd10,
                     S_EXP_SCAN = 5'd11,
                     S_RES_ONE  = 5'd12,
                     S_EXP_INIT = 5'd13,
                     S_SQ_INIT  = 5'd14,
                     S_SQ_DONE  = 5'd15,
                     S_MUL_INIT = 5'd16,
                     S_MUL_DONE = 5'd17,
                     S_EXP_NEXT = 5'd18,
                     S_OUT      = 5'd19,
                     S_DONE     = 5'd20;

    assign x_sel = mode;

    always @(*) begin
        n_en       = 1'b0;
        e_en       = 1'b0;
        e_sel      = 1'b0;
        y_en       = 1'b0;
        y_sel      = 2'd0;
        b_en       = 1'b0;
        r_en       = 1'b0;
        r_sel      = 3'd0;
        p_en       = 1'b0;
        p_clr      = 1'b0;
        err_en     = 1'b0;
        a_shl      = 1'b0;
        sub        = 1'b0;
        step_clr   = 1'b1;          // step counts only in S_LOAD_*, S_MM_*, S_OUT
        step_en    = 1'b0;
        exp_clr    = 1'b0;
        exp_en     = 1'b0;
        dout_valid = 1'b0;
        done       = 1'b0;
        case (state)
            S_IDLE: ;               // defaults only (step cleared)
            S_LOAD_N, S_LOAD_E, S_LOAD_B: begin
                n_en     = 1'b1;
                e_en     = 1'b1;
                y_en     = 1'b1;
                step_en  = 1'b1;
                step_clr = byte_last;
            end
            S_CHECK: begin
                err_en  = 1'b1;
                exp_clr = 1'b1;
            end
            S_ERROR: begin
                r_en  = 1'b1;
                r_sel = 3'd3;
            end
            S_RED_INIT: begin
                p_en  = 1'b1;
                p_clr = 1'b1;
            end
            S_MM_DBL: begin
                a_shl    = 1'b1;
                sub      = 1'b1;
                p_en     = 1'b1;
                y_en     = 1'b1;
                y_sel    = 2'd1;
                step_clr = 1'b0;
                step_en  = ~y_msb;
            end
            S_MM_ADD: begin
                p_en     = 1'b1;
                step_clr = 1'b0;
            end
            S_MM_SUB: begin
                sub      = 1'b1;
                p_en     = 1'b1;
                step_clr = 1'b0;
                step_en  = 1'b1;
            end
            S_RED_DONE: begin
                b_en = 1'b1;
            end
            S_EXP_SCAN: begin
                e_en   = ~e_msb & ~exp_last;
                e_sel  = 1'b1;
                exp_en = ~e_msb & ~exp_last;
            end
            S_RES_ONE: begin
                r_en  = 1'b1;
                r_sel = 3'd4;
            end
            S_EXP_INIT: begin
                r_en   = 1'b1;
                r_sel  = 3'd1;
                e_en   = ~exp_last;
                e_sel  = 1'b1;
                exp_en = ~exp_last;
            end
            S_SQ_INIT, S_MUL_INIT: begin
                y_en  = 1'b1;
                y_sel = 2'd2;
                p_en  = 1'b1;
                p_clr = 1'b1;
            end
            S_SQ_DONE, S_MUL_DONE: begin
                r_en  = 1'b1;
                r_sel = 3'd0;
            end
            S_EXP_NEXT: begin
                e_en   = ~exp_last;
                e_sel  = 1'b1;
                exp_en = ~exp_last;
            end
            S_OUT: begin
                dout_valid = 1'b1;
                r_en       = 1'b1;
                r_sel      = 3'd2;
                step_clr   = 1'b0;
                step_en    = 1'b1;
            end
            S_DONE: begin
                done = 1'b1;
            end
            default: ;
        endcase
    end

endmodule
