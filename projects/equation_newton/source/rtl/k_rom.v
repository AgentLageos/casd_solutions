`timescale 1ns/1ps
// factor k of the derivative coefficient k * a_k as binary32: addr = k - 1 (0..5)
// gives 1.0 .. 6.0; addresses 6, 7 are never multiplied into a stored product (0.0)
module k_rom (
    input  wire [2:0]  addr,
    output reg  [31:0] k
);

    always @(*) begin
        case (addr)
            3'd0:    k = 32'h3f800000;   // 1.0
            3'd1:    k = 32'h40000000;   // 2.0
            3'd2:    k = 32'h40400000;   // 3.0
            3'd3:    k = 32'h40800000;   // 4.0
            3'd4:    k = 32'h40a00000;   // 5.0
            3'd5:    k = 32'h40c00000;   // 6.0
            default: k = 32'h00000000;
        endcase
    end

endmodule
