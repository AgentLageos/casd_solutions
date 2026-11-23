`timescale 1ns/1ps
// round to nearest even and pack. sig = normalized significand (hidden bit set),
// low = bits below it (low[LW-1] = guard, the rest = sticky), exp = biased exponent
// (signed, E+2 bits). The rounding carry increments the exponent. After rounding:
// exp >= 2^E - 1 -> +-Inf and overflow, exp <= 0 -> +-0 and underflow (flush to zero).
module fp_round #(
    parameter E  = 8,
    parameter M  = 23,
    parameter LW = 24
)(
    input  wire                sign,
    input  wire signed [E+1:0] exp,
    input  wire [M:0]          sig,
    input  wire [LW-1:0]       low,
    output wire [E+M:0]        out,
    output wire                overflow,
    output wire                underflow
);

    localparam signed [E+1:0] EMAX = (1 << E) - 1;

    wire guard  = low[LW-1];
    wire sticky = |low[LW-2:0];
    wire inc    = guard & (sticky | sig[0]);

    // sig + inc in M+2 bits: a carry out means 1.11..1 rounded up to 10.00..0, the
    // mantissa field r[M-1:0] is then 0 and the exponent goes up by one
    wire [M+1:0]        r     = {1'b0, sig} + {{(M+1){1'b0}}, inc};
    wire signed [E+1:0] exp_r = exp + $signed({{(E+1){1'b0}}, r[M+1]});

    assign overflow  = (exp_r >= EMAX);
    assign underflow = (exp_r <= 0);
    assign out = overflow  ? {sign, {E{1'b1}}, {M{1'b0}}} :
                 underflow ? {sign, {(E+M){1'b0}}} :
                             {sign, exp_r[E-1:0], r[M-1:0]};

    wire unused = &{1'b0, r[M]};

endmodule
