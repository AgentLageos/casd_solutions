`timescale 1ns/1ps
// up counter with synchronous clear (priority) and enable, asynchronous reset
module counter #(
    parameter WIDTH = 5
)(
    input  wire             clk,
    input  wire             rst,
    input  wire             clr,
    input  wire             en,
    output reg  [WIDTH-1:0] q
);

    always @(posedge clk or negedge rst) begin
        if (!rst)
            q <= {WIDTH{1'b0}};
        else if (clr)
            q <= {WIDTH{1'b0}};
        else if (en)
            q <= q + {{(WIDTH-1){1'b0}}, 1'b1};
    end

endmodule
