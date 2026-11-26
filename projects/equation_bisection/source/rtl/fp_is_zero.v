`timescale 1ns/1ps
// zero = exponent field 0 (+-0; results of horner_poly are canonical, no denormals)
module fp_is_zero #(
    parameter E = 8,
    parameter M = 23
)(
    input  wire [E+M:0] a,
    output wire         zero
);

    assign zero = ~|a[E+M-1:M];

    wire unused = &{1'b0, a[E+M], a[M-1:0]};

endmodule
