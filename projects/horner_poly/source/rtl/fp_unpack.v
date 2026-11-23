`timescale 1ns/1ps
// floating-point unpack: sign, biased exponent, significand with explicit hidden bit.
// Exponent 0 (zero or denormal) gives significand 0 and is_zero (flush to zero),
// exponent all ones gives is_inf (Inf or NaN).
module fp_unpack #(
    parameter E = 8,
    parameter M = 23
)(
    input  wire [E+M:0] a,
    output wire         sign,
    output wire [E-1:0] exp,
    output wire [M:0]   sig,
    output wire         is_zero,
    output wire         is_inf
);

    assign sign    = a[E+M];
    assign exp     = a[E+M-1:M];
    assign is_zero = ~|exp;
    assign is_inf  = &exp;
    assign sig     = is_zero ? {(M+1){1'b0}} : {1'b1, a[M-1:0]};

endmodule
