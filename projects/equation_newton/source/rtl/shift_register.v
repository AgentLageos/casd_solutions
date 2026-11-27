`timescale 1ns/1ps
// left shift register: clr (priority) loads 0, en shifts d in at the LSB
module shift_register #(
    parameter WIDTH = 25
)(
    input  wire             clk,
    input  wire             rst,
    input  wire             clr,
    input  wire             en,
    input  wire             d,
    output reg  [WIDTH-1:0] q
);

    always @(posedge clk or negedge rst) begin
        if (!rst)
            q <= {WIDTH{1'b0}};
        else if (clr)
            q <= {WIDTH{1'b0}};
        else if (en)
            q <= {q[WIDTH-2:0], d};
    end

endmodule
