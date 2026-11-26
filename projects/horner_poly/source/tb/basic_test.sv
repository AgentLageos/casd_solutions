`timescale 1ns/1ps
// the examples of python/horner_poly_ref.py (basic set), coefficients change per vector
module basic_test;
  `include "tb_utils.svh"
  `include "horner_poly_params.svh"   // generated: N, E, M, W, L, QNAN, `TB_SDF

  localparam PERIOD = 10;           // see create_clock in syn/genout/<variant>/sdc/horner_poly.sdc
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
  initial $sdf_annotate(`TB_SDF, dut);   // generated: lay/genout/<variant>/results/
`endif

  // watchdog: a hanging test fails instead of running forever
  initial begin
    #(PERIOD * 400000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("basic_test");
  end

  initial begin
    tb_dump("basic_test");
    init_seed;
    do_reset;
    run_set("basic", 0);
    check_protocol;
    tb_finish("basic_test");
  end
endmodule
