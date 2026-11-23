`timescale 1ns/1ps
// unsigned comparator, lt = a < b
module cmp_lt #(
    parameter WIDTH = 31
)(
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    output wire             lt
);

    assign lt = a < b;

endmodule
