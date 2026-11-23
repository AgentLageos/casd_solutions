`timescale 1ns/1ps
// corner set: special x, Inf/NaN in x and every coefficient, denormals, overflow in fmul/fadd\n// and by rounding, underflow flush, signed zeros, cancellation, RNE ties, rounding carry, sticky
module corner_test;
  `include "tb_utils.svh"
  `include "horner_poly_params.svh"   // generated: N, E, M, W, L, QNAN

  localparam PERIOD = 10;           // same as create_clock in syn/sdc/horner_poly.sdc
  reg          clk = 0;
  reg          rst = 0;
  reg          x_valid = 0;
  reg  [W-1:0] x = 0;
  reg  [W-1:0] a [0:N];
  wire         y_valid;
  wire [W-1:0] y;
  wire         overflow;
  wire         invalid;
  wire         busy;

  // after the signal declarations: ncvlog needs declare-before-use
  `include "horner_poly_tb.svh"
  `include "horner_poly_dut.svh"     // generated: horner_poly dut (...), a[k] -> port ak

  always #(PERIOD/2) clk = ~clk;

`ifdef SDF
  initial $sdf_annotate("../lay/results/horner_poly.sdf", dut);
`endif

  // watchdog: a hanging test fails instead of running forever
  initial begin
    #(PERIOD * 400000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("corner_test");
  end

  initial begin
    tb_dump("corner_test");
    init_seed;
    do_reset;
    run_set("corner", 0);
    check_protocol;
    tb_finish("corner_test");
  end
endmodule
