`timescale 1ns/1ps
// equality comparator, eq = (a == b)
module eq_cmp #(
    parameter WIDTH = 32
)(
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    output wire             eq
);

    assign eq = (a == b);

endmodule
