`timescale 1ns/1ps
// adder/subtracter, s = sub ? a - b : a + b (two's complement, carry out dropped)
module addsub #(
    parameter WIDTH = 28
)(
    input  wire             sub,
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    output wire [WIDTH-1:0] s
);

    assign s = a + (b ^ {WIDTH{sub}}) + {{(WIDTH-1){1'b0}}, sub};

endmodule
