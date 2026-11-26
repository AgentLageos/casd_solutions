`timescale 1ns/1ps
// one vector per way through the FSM (branch set); at RTL level also checks that all 34
// transitions of doc/design.md were taken and no other one
module branch_test;
  `include "tb_utils.svh"

  localparam PERIOD = 10;           // same as create_clock in syn/sdc/equation_bisection.sdc
  reg         clk = 0;
  reg         rst = 0;
  reg         start = 0;
  reg  [31:0] din = 0;
  reg         din_valid = 0;
  wire [31:0] root;
  wire [6:0]  status;
  wire [7:0]  iters;
  wire        done;
  wire        busy;

  // after the signal declarations: ncvlog needs declare-before-use
  `include "equation_bisection_tb.svh"

  equation_bisection dut (
    .clk(clk), .rst(rst), .start(start), .din(din), .din_valid(din_valid),
    .root(root), .status(status), .iters(iters), .done(done), .busy(busy));

  always #(PERIOD/2) clk = ~clk;

`ifdef SDF
  initial $sdf_annotate("../lay/results/equation_bisection.sdf", dut);
`endif

  // watchdog: a hanging FSM fails the test instead of running forever
  initial begin
    #(PERIOD * 200000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("branch_test");
  end

  initial begin
    tb_dump("branch_test");
    init_seed;
    do_reset;
    run_set("branch", 0);
`ifndef GATE
    `CHECK_EQ("FSM transitions taken (of 34)", trans_hit(1), 34)
`endif
    check_protocol;
    tb_finish("branch_test");
  end
endmodule
