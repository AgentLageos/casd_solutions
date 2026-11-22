`timescale 1ns/1ps
// FSM of modexp: state register, mode register (return target of the shared
// modular multiplier S_MM_*) and next-state logic. State names and codes as in
// doc/design.md section 9; modexp_control_decoder uses the same codes.
module modexp_state_handler (
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire       byte_last,
    input  wire       n_lt2,
    input  wire       y_msb,
    input  wire       step_last,
    input  wire       e_msb,
    input  wire       exp_last,
    output reg  [4:0] state,
    output reg  [1:0] mode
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

    localparam [1:0] MODE_RED = 2'd0,
                     MODE_SQ  = 2'd1,
                     MODE_MUL = 2'd2;

    reg [4:0] next_state;
    reg [4:0] mm_done_state;
    reg [1:0] next_mode;

    // return target of the modular multiplier
    always @(*) begin
        case (mode)
            MODE_SQ:  mm_done_state = S_SQ_DONE;
            MODE_MUL: mm_done_state = S_MUL_DONE;
            default:  mm_done_state = S_RED_DONE;
        endcase
    end

    always @(*) begin
        next_state = state;
        next_mode  = mode;
        case (state)
            S_IDLE:     if (start) next_state = S_LOAD_N;
            S_LOAD_N:   if (byte_last) next_state = S_LOAD_E;
            S_LOAD_E:   if (byte_last) next_state = S_LOAD_B;
            S_LOAD_B:   if (byte_last) next_state = S_CHECK;
            S_CHECK:    next_state = n_lt2 ? S_ERROR : S_RED_INIT;
            S_ERROR:    next_state = S_OUT;
            S_RED_INIT: begin
                next_state = S_MM_DBL;
                next_mode  = MODE_RED;
            end
            S_MM_DBL: begin
                if (y_msb)
                    next_state = S_MM_ADD;
                else if (step_last)
                    next_state = mm_done_state;
            end
            S_MM_ADD:   next_state = S_MM_SUB;
            S_MM_SUB:   next_state = step_last ? mm_done_state : S_MM_DBL;
            S_RED_DONE: next_state = S_EXP_SCAN;
            S_EXP_SCAN: begin
                if (e_msb)
                    next_state = S_EXP_INIT;
                else if (exp_last)
                    next_state = S_RES_ONE;
            end
            S_RES_ONE:  next_state = S_OUT;
            S_EXP_INIT: next_state = exp_last ? S_OUT : S_SQ_INIT;
            S_SQ_INIT: begin
                next_state = S_MM_DBL;
                next_mode  = MODE_SQ;
            end
            S_SQ_DONE:  next_state = e_msb ? S_MUL_INIT : S_EXP_NEXT;
            S_MUL_INIT: begin
                next_state = S_MM_DBL;
                next_mode  = MODE_MUL;
            end
            S_MUL_DONE: next_state = S_EXP_NEXT;
            S_EXP_NEXT: next_state = exp_last ? S_OUT : S_SQ_INIT;
            S_OUT:      if (byte_last) next_state = S_DONE;
            S_DONE:     next_state = S_IDLE;
            default:    next_state = S_IDLE;
        endcase
    end

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            state <= S_IDLE;
            mode  <= MODE_RED;
        end else begin
            state <= next_state;
            mode  <= next_mode;
        end
    end

endmodule
