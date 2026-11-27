`timescale 1ns/1ps
// exit code -> one-hot status and root source (doc/design.md section 8). The code is
// the status bit index: 0 converged, 1 exact, 2 maxiter, 3 stalled, 4 derivzero,
// 5 diverged, 6 invalid, 7 overflow. Codes 4..7 are errors with root QNAN (r_sel = 1).
module status_decoder (
    input  wire [2:0] exit_code,
    output reg  [7:0] status,
    output wire       r_sel
);

    always @(*) begin
        case (exit_code)
            3'd0:    status = 8'b00000001;   // EX_CONV
            3'd1:    status = 8'b00000010;   // EX_EXACT
            3'd2:    status = 8'b00000100;   // EX_MAXITER
            3'd3:    status = 8'b00001000;   // EX_STALL
            3'd4:    status = 8'b00010000;   // EX_DERIVZERO
            3'd5:    status = 8'b00100000;   // EX_DIVERGED
            3'd6:    status = 8'b01000000;   // EX_INVALID
            default: status = 8'b10000000;   // EX_OVERFLOW
        endcase
    end

    assign r_sel = exit_code[2];

endmodule
