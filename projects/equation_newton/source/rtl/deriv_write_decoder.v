`timescale 1ns/1ps
// write enables of the derivative coefficients D0..D5. In S_DERIV (der = 1) the
// product a_{j+1} * (j+1) issued at STEP = j leaves the 2-stage fp_mul at STEP = j + 3
// and is written to D[j]. d_wr = one of them is written (enables the overflow flag).
module deriv_write_decoder (
    input  wire       der,
    input  wire [4:0] step,
    output wire [5:0] d_we,
    output wire       d_wr
);

    genvar j;
    generate
        for (j = 0; j < 6; j = j + 1) begin : g_we
            assign d_we[j] = der && (step == j + 3);
        end
    endgenerate

    assign d_wr = |d_we;

endmodule
