`timescale 1ns/1ps
// exit code -> one-hot status and root source (doc/design.md section 8).
// Codes 0..6 are the status bit index (converged, exact at m, maxiter, nosign,
// invalid, overflow, stalled), 7 = exact at a, 8 = exact at b.
// r_sel: 0 = M, 1 = A, 2 = B, 3 = QNAN
module status_decoder (
    input  wire [3:0] exit_code,
    output reg  [6:0] status,
    output reg  [1:0] r_sel
);

    always @(*) begin
        case (exit_code)
            4'd0:    begin status = 7'b0000001; r_sel = 2'd0; end   // EX_CONV
            4'd1:    begin status = 7'b0000010; r_sel = 2'd0; end   // EX_EXACT_M
            4'd2:    begin status = 7'b0000100; r_sel = 2'd0; end   // EX_MAXITER
            4'd3:    begin status = 7'b0001000; r_sel = 2'd3; end   // EX_NOSIGN
            4'd4:    begin status = 7'b0010000; r_sel = 2'd3; end   // EX_INVALID
            4'd5:    begin status = 7'b0100000; r_sel = 2'd3; end   // EX_OVERFLOW
            4'd6:    begin status = 7'b1000000; r_sel = 2'd0; end   // EX_STALL
            4'd7:    begin status = 7'b0000010; r_sel = 2'd1; end   // EX_EXACT_A
            4'd8:    begin status = 7'b0000010; r_sel = 2'd2; end   // EX_EXACT_B
            default: begin status = 7'b0000000; r_sel = 2'd3; end   // unused codes
        endcase
    end

endmodule
