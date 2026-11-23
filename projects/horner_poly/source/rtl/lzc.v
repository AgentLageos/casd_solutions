`timescale 1ns/1ps
// leading zero counter, n = number of zeros above the highest one (WIDTH if a = 0)
module lzc #(
    parameter WIDTH = 28,
    parameter CW    = 5             // $clog2(WIDTH + 1)
)(
    input  wire [WIDTH-1:0] a,
    output reg  [CW-1:0]    n
);

    localparam [31:0]   NMAX32 = WIDTH;
    localparam [CW-1:0] NMAX   = NMAX32[CW-1:0];

    integer i;
    reg     found;

    always @(*) begin
        n     = NMAX;
        found = 1'b0;
        for (i = WIDTH - 1; i >= 0; i = i - 1) begin
            if (!found && a[i]) begin
                n     = NMAX - 1'b1 - i[CW-1:0];
                found = 1'b1;
            end
        end
    end

endmodule
