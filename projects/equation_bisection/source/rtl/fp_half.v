`timescale 1ns/1ps
// float / 2 for a finite input: exponent - 1, exact; a result below the smallest
// normal number (biased exponent <= 1) is flushed to a zero with the sign of a
module fp_half #(
    parameter E = 8,
    parameter M = 23
)(
    input  wire [E+M:0] a,
    output wire [E+M:0] out
);

    wire [E-1:0] e = a[E+M-1:M];
    wire         flush = (e <= {{(E-1){1'b0}}, 1'b1});

    assign out = flush ? {a[E+M], {(E+M){1'b0}}}
                       : {a[E+M], e - {{(E-1){1'b0}}, 1'b1}, a[M-1:0]};

endmodule
