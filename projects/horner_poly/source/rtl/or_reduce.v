`timescale 1ns/1ps
// OR of all bits, y = |a
module or_reduce #(
    parameter WIDTH = 8
)(
    input  wire [WIDTH-1:0] a,
    output wire             y
);

    assign y = |a;

endmodule
