`timescale 1ns/1ps
// unsigned multiplier, p = a * b
module multiplier #(
    parameter WA = 24,
    parameter WB = 12
)(
    input  wire [WA-1:0]    a,
    input  wire [WB-1:0]    b,
    output wire [WA+WB-1:0] p
);

    assign p = a * b;

endmodule
