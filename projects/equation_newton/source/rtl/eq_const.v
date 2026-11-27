`timescale 1ns/1ps
// comparator against a constant, eq = (a == VALUE)
module eq_const #(
    parameter WIDTH = 4,
    parameter VALUE = 0
)(
    input  wire [WIDTH-1:0] a,
    output wire             eq
);

    assign eq = (a == VALUE[WIDTH-1:0]);

endmodule
