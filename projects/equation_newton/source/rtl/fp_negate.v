`timescale 1ns/1ps
// conditional float negation: out = neg ? -a : a (sign bit flip)
module fp_negate #(
    parameter W = 32
)(
    input  wire         neg,
    input  wire [W-1:0] a,
    output wire [W-1:0] out
);

    assign out = {a[W-1] ^ neg, a[W-2:0]};

endmodule
