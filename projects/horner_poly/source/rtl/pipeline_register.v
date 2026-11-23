`timescale 1ns/1ps
// optional pipeline cut: a dff_reg if ENABLE = 1, a plain wire if ENABLE = 0
module pipeline_register #(
    parameter WIDTH  = 32,
    parameter ENABLE = 1
)(
    input  wire             clk,
    input  wire             rst,
    input  wire [WIDTH-1:0] d,
    output wire [WIDTH-1:0] q
);

    generate
        if (ENABLE) begin : g_reg
            dff_reg #(.WIDTH(WIDTH)) u_reg (.clk(clk), .rst(rst), .d(d), .q(q));
        end else begin : g_wire
            assign q = d;
            // clk and rst are unused without the register
            wire unused = &{1'b0, clk, rst};
        end
    endgenerate

endmodule
