`timescale 1ns/1ps
// random vectors (gen_vectors.py random + small_n) against the bit-accurate model
module random_test;
  `include "tb_utils.svh"

  localparam PERIOD = 20;           // same as create_clock in syn/sdc/modexp.sdc
  reg        clk = 0;
  reg        rst = 0;
  reg        start = 0;
  reg  [7:0] din = 0;
  wire [7:0] dout;
  wire       dout_valid;
  wire       done;
  wire       error;

  // after the signal declarations: ncvlog needs declare-before-use, the tasks
  // in modexp_tb.svh drive and sample these signals
  `include "modexp_tb.svh"

  modexp dut (
    .clk        (clk),
    .rst        (rst),
    .start      (start),
    .din        (din),
    .dout       (dout),
    .dout_valid (dout_valid),
    .done       (done),
    .error      (error)
  );

  always #(PERIOD/2) clk = ~clk;

`ifdef SDF
  initial $sdf_annotate("../lay/results/modexp.sdf", dut);
`endif

  // watchdog: a hanging FSM fails the test instead of running forever
  initial begin
    #(PERIOD * 2000000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("random_test");
  end

  initial begin
    tb_dump("random_test");
    tb_ok_max = 40;                 // 100 vectors x 7 checks: print a sample + every mismatch
    do_reset;
    check_set("random");
    check_set("small_n");
    tb_finish("random_test");
  end
endmodule
