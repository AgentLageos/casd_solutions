`timescale 1ns/1ps
// fadd normalization. sum = carry, P significand bits, guard, round, sticky (P+4 bits),
// lz = leading zeros of sum. Carry (lz = 0): shift right by 1 (sticky kept), exponent + 1;
// else shift left by lz - 1, exponent - (lz - 1). zero = sum is 0 (lz = P+4).
// norm = P significand bits (hidden bit first), guard, round, sticky.
module fp_add_normalize #(
    parameter E  = 8,
    parameter M  = 23,
    parameter CW = 5
)(
    input  wire [M+4:0]        sum,
    input  wire [CW-1:0]       lz,
    input  wire [E-1:0]        exp,
    output wire [M+3:0]        norm,
    output wire signed [E+1:0] exp_n,
    output wire                zero
);

    localparam [31:0]   LZ_ZERO32 = M + 5;
    localparam [CW-1:0] LZ_ZERO   = LZ_ZERO32[CW-1:0];

    wire           carry   = sum[M+4];
    wire [CW-1:0]  sh      = carry ? {CW{1'b0}} : lz - 1'b1;
    wire [M+4:0]   shifted = sum << sh;

    assign norm  = carry ? {sum[M+4:2], sum[1] | sum[0]} : shifted[M+3:0];
    assign exp_n = $signed({2'b00, exp}) + $signed({{(E+1){1'b0}}, carry})
                 - $signed({{(E+2-CW){1'b0}}, sh});
    assign zero  = (lz == LZ_ZERO);

    wire unused = &{1'b0, shifted[M+4]};

endmodule
