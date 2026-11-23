`timescale 1ns/1ps
// DEPTH registers in a row (DEPTH >= 1), q = d delayed by DEPTH cycles
module delay_line #(
    parameter WIDTH = 32,
    parameter DEPTH = 1
)(
    input  wire             clk,
    input  wire             rst,
    input  wire [WIDTH-1:0] d,
    output wire [WIDTH-1:0] q
);

    wire [WIDTH-1:0] stage [0:DEPTH];
    assign stage[0] = d;

    genvar i;
    generate
        for (i = 0; i < DEPTH; i = i + 1) begin : g_stage
            dff_reg #(.WIDTH(WIDTH)) u_reg (.clk(clk), .rst(rst), .d(stage[i]), .q(stage[i+1]));
        end
    endgenerate

    assign q = stage[DEPTH];

endmodule
