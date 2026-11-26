`timescale 1ns/1ps
// reset values; asynchronous reset (asserted in the middle of the low clock phase) in every
// phase of a run: start, load, S_CHECK, f(a)/f(b) issue and wait, the checks, the loop
// (fp_add pipe, f(m) wait, updates), S_RESULT, S_DONE and idle after done. Outputs must drop
// at once, and the next run after the release must be correct.
module reset_test;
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
    #(PERIOD * 2000000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("reset_test");
  end

  // vector i, contiguous load; at the falling edge before cycle p (0 = start cycle) rst is
  // pulled low 2 ns later (clk low), the outputs are checked 1 ns after that, released after
  // 2 cycles. p beyond done: reset while idle.
  task automatic run_with_reset(input integer i, input integer p);
    integer k;
    begin
      for (k = 0; k <= p; k = k + 1) begin
        if (k == p) begin
          #2 rst = 1'b0;
          #1;
          `CHECK_EQ($sformatf("async reset %0d cycles after start: {busy,done}", p), {busy, done}, 2'b00)
          `CHECK_EQ($sformatf("async reset %0d cycles after start: {iters,status,root}", p),
                    {iters, status, root}, {(W+15){1'b0}})
          start = 1'b0;
          din_valid = 1'b0;
          repeat (2) @(negedge clk);
          rst = 1'b1;
          @(negedge clk);
        end else begin
          start = (k == 0);
          din_valid = (k >= 1 && k <= NW);
          din = (k >= 1 && k <= NW) ? v_in[i*NW+k-1] : $urandom;
          @(negedge clk);
        end
      end
    end
  endtask

  initial begin
    tb_dump("reset_test");
    init_seed;
    do_reset;
    begin : points
      integer j, p, n, c;
      integer pts [0:24];
      load_vectors("basic");
      c = 12 + v_cyc[0];               // basic[0]: done in cycle 12 + C after the start cycle
      // start, load, S_CHECK, f(a)/f(b) issue, wait, capture, checks, first pass, second
      // pass, f(m) wait, S_RESULT, S_DONE, idle after done
      pts[0] = 0;  pts[1] = 1;  pts[2] = 6;  pts[3] = 11; pts[4] = 12; pts[5] = 13;
      pts[6] = 14; pts[7] = 15; pts[8] = 30; pts[9] = 43; pts[10] = 44; pts[11] = 45;
      pts[12] = 46; pts[13] = 47; pts[14] = 48; pts[15] = 50; pts[16] = 52; pts[17] = 53;
      pts[18] = 54; pts[19] = 70; pts[20] = 86; pts[21] = 87; pts[22] = c - 1; pts[23] = c;
      pts[24] = c + 5;
      n = 0;
      for (j = 0; j < 25; j = j + 1) begin
        load_vectors("basic");
        p = pts[j];
        run_with_reset(0, p);
        // a full run after the reset, alternating sets
        load_vectors(j % 2 ? "branch" : "basic");
        run_vec(n % nvec);
        n = n + 3;
      end
    end
    check_protocol;
    tb_finish("reset_test");
  end
endmodule
