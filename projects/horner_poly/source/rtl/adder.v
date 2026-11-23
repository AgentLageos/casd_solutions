`timescale 1ns/1ps
// adder, s = a + b (carry out dropped)
module adder #(
    parameter WIDTH = 48
)(
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    output wire [WIDTH-1:0] s
);

    assign s = a + b;

endmodule
