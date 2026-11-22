`timescale 1ns/1ps
// N:1 multiplexer, input i is in[i*WIDTH +: WIDTH], out = 0 for sel >= N
module mux_n #(
    parameter N     = 4,
    parameter WIDTH = 32,
    parameter SW    = $clog2(N)
)(
    input  wire [SW-1:0]      sel,
    input  wire [N*WIDTH-1:0] in,
    output reg  [WIDTH-1:0]   out
);

    integer i;

    always @(*) begin
        out = {WIDTH{1'b0}};
        for (i = 0; i < N; i = i + 1)
            if (sel == i[SW-1:0])
                out = in[i*WIDTH +: WIDTH];
    end

endmodule
