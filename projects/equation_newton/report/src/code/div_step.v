`timescale 1ns/1ps
// one step of the restoring significand division: ge = rem >= d (quotient bit),
// rem_next = (ge ? rem - d : rem) * 2. rem < 2*d < 2^W, so rem_next fits in W bits.
module div_step #(
    parameter W = 25
)(
    input  wire [W-1:0] rem,
    input  wire [W-2:0] d,
    output wire         ge,
    output wire [W-1:0] rem_next
);

    wire [W:0]   diff;
    wire [W-1:0] kept;

    // W+1 bits: diff[W] is the sign, set when rem < d
    addsub #(.WIDTH(W + 1)) u_trial_subtracter (
        .sub(1'b1), .a({1'b0, rem}), .b({2'b00, d}), .s(diff));
    assign ge = ~diff[W];
    mux2 #(.WIDTH(W)) u_restore_mux (
        .sel(ge), .in0(rem), .in1(diff[W-1:0]), .out(kept));
    assign rem_next = {kept[W-2:0], 1'b0};

    wire unused = &{1'b0, kept[W-1]};

endmodule
