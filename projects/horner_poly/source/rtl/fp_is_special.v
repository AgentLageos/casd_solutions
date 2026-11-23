`timescale 1ns/1ps
// special = exponent all ones (Inf or NaN)
module fp_is_special #(
    parameter E = 8,
    parameter M = 23
)(
    input  wire [E+M:0] a,
    output wire         special
);

    assign special = &a[E+M-1:M];

    wire unused = &{1'b0, a[E+M], a[M-1:0]};

endmodule
