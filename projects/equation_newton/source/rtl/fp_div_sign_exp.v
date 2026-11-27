`timescale 1ns/1ps
// sign and biased exponent of the quotient f / f' before rounding:
// sign = s_f ^ s_d, exp = e_f - e_d + BIAS - lt (signed, E+2 bits). lt = m_f < m_d,
// then the quotient significand 2*m_f/m_d is normalized to [1, 2) and the exponent
// is one lower.
module fp_div_sign_exp #(
    parameter E = 8
)(
    input  wire                sf,
    input  wire                sd,
    input  wire [E-1:0]        ef,
    input  wire [E-1:0]        ed,
    input  wire                lt,
    output wire                sign,
    output wire signed [E+1:0] exp
);

    localparam signed [E+1:0] BIAS = (1 << (E - 1)) - 1;

    assign sign = sf ^ sd;
    assign exp  = $signed({2'b00, ef}) - $signed({2'b00, ed}) + BIAS
                - $signed({{(E+1){1'b0}}, lt});

endmodule
