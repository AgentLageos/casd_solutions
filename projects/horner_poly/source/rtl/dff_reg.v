`timescale 1ns/1ps
// register with asynchronous active-low reset, loads every cycle
module dff_reg #(
    parameter WIDTH = 32
)(
    input  wire             clk,
    input  wire             rst,
    input  wire [WIDTH-1:0] d,
    output reg  [WIDTH-1:0] q
);

    always @(posedge clk or negedge rst) begin
        if (!rst)
            q <= {WIDTH{1'b0}};
        else
            q <= d;
    end

endmodule
