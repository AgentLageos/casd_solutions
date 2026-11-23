`timescale 1ns/1ps
// random vectors against the bit-accurate model: random ([-1, 1]), wide (2^-70..2^70),\n// bits (random bit patterns incl. Inf/NaN/denormals)
module random_test;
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
    tb_finish("random_test");
  end

  initial begin
    tb_dump("random_test");
    tb_ok_max = 40;                 // 600 vectors: print a sample + every mismatch
    init_seed;
    do_reset;
    run_set("random", 0);
    run_set("wide", 0);
    run_set("bits", 0);
    check_protocol;
    tb_finish("random_test");
  end
endmodule
