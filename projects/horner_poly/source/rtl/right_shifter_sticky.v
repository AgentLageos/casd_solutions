`timescale 1ns/1ps
// right shifter with sticky bit: q = a >> d, the OR of all shifted-out bits is ORed
// into q[0]. d may be larger than WIDTH (then q = {0, |a}).
module right_shifter_sticky #(
    parameter WIDTH = 27,
    parameter SW    = 8             // width of the shift amount
)(
    input  wire [WIDTH-1:0] a,
    input  wire [SW-1:0]    d,
    output wire [WIDTH-1:0] q
);

    localparam [31:0] LIMIT = WIDTH;   // SW <= 32

    // {a, 0} >> d: upper half = shifted value, lower half = shifted-out bits
    wire [2*WIDTH-1:0] ext   = {a, {WIDTH{1'b0}}} >> d;
    wire               far   = ({{(32-SW){1'b0}}, d} >= LIMIT);
    wire [WIDTH-1:0]   value = far ? {WIDTH{1'b0}} : ext[2*WIDTH-1:WIDTH];
    wire               sticky = far ? |a : |ext[WIDTH-1:0];

    assign q = {value[WIDTH-1:1], value[0] | sticky};

endmodule
