`timescale 1ns/1ps
// corner set: Inf/NaN in every word, every overflow source (f, each k*a_k, f', f/f', x - q),
// f/f' flushed to 0, f'(x) = 0, exact roots incl. +-0, max_iter 0/1/2/255 and junk bits,
// tol and bound extremes (0, -0, denormal, negative, huge, equal to a step), denormal inputs,
// stall and 2-cycles, multiple roots
module corner_test;
  `include "tb_utils.svh"

  localparam PERIOD = 10;           // same as create_clock in syn/sdc/equation_newton.sdc
  reg         clk = 0;
  reg         rst = 0;
  reg         start = 0;
  reg  [31:0] din = 0;
  reg         din_valid = 0;
  wire [31:0] root;
  wire [7:0]  status;
  wire [7:0]  iters;
  wire        done;
  wire        busy;

  // after the signal declarations: ncvlog needs declare-before-use
  `include "equation_newton_tb.svh"

  equation_newton dut (
    .clk(clk), .rst(rst), .start(start), .din(din), .din_valid(din_valid),
    .root(root), .status(status), .iters(iters), .done(done), .busy(busy));

  always #(PERIOD/2) clk = ~clk;

`ifdef SDF
  initial $sdf_annotate("../lay/results/equation_newton.sdf", dut);
`endif

  // watchdog: a hanging FSM fails the test instead of running forever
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
    run_set("corner", 2);
    check_protocol;
    tb_finish("corner_test");
  end
endmodule
