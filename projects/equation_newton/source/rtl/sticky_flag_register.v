`timescale 1ns/1ps
// sticky flag: cleared by clr, set when en & d, holds otherwise
module sticky_flag_register (
    input  wire clk,
    input  wire rst,
    input  wire clr,
    input  wire en,
    input  wire d,
    output reg  q
);

    always @(posedge clk or negedge rst) begin
        if (!rst)
            q <= 1'b0;
        else if (clr)
            q <= 1'b0;
        else if (en && d)
            q <= 1'b1;
    end

endmodule
