`timescale 1ns/1ps
// comparator against a constant, eq = (a == VALUE)
module eq_const #(
    parameter WIDTH = 5,
    parameter [WIDTH-1:0] VALUE = 0
)(
    input  wire [WIDTH-1:0] a,
    output wire             eq
);

    assign eq = (a == VALUE);

endmodule
