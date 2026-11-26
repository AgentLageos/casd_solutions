`timescale 1ns/1ps
// coefficient storage C0..C6 (7 x W flip-flops): C[waddr] <= d when we,
// all words read in parallel (they drive the coefficient ports of horner_poly)
module coef_storage #(
    parameter W = 32
)(
    input  wire         clk,
    input  wire         rst,
    input  wire         we,
    input  wire [2:0]   waddr,
    input  wire [W-1:0] d,
    output wire [W-1:0] c0,
    output wire [W-1:0] c1,
    output wire [W-1:0] c2,
    output wire [W-1:0] c3,
    output wire [W-1:0] c4,
    output wire [W-1:0] c5,
    output wire [W-1:0] c6
);

    reg [W-1:0] c [0:6];
    integer i;

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            for (i = 0; i < 7; i = i + 1)
                c[i] <= {W{1'b0}};
        end else if (we && waddr != 3'd7) begin
            c[waddr] <= d;
        end
    end

    assign c0 = c[0];
    assign c1 = c[1];
    assign c2 = c[2];
    assign c3 = c[3];
    assign c4 = c[4];
    assign c5 = c[5];
    assign c6 = c[6];

endmodule
