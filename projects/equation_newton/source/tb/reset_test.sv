`timescale 1ns/1ps
// reset values; asynchronous reset (asserted in the middle of the low clock phase) in every
// phase of a run: start, load, S_CHECK, the derivative pipeline, the f and f' evaluations
// (issue, wait, check), the divider (init, steps, rounding), the x - q pipeline, the update,
// the second pass, S_RESULT, S_DONE and idle after done. Outputs must drop at once, and the
// next run after the release must be correct.
module reset_test;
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
    #(PERIOD * 4000000);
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
                    {iters, status, root}, {(W+16){1'b0}})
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
      integer pts [0:35];
      load_vectors("basic");
      c = 12 + v_cyc[0];               // basic[0] (x^2 - 2 from 1): done in cycle 12 + C = 514
      // cycle map of basic[0] from the start cycle 0 (python/equation_newton_ref.py, PASS = 98):
      // load 1..11, S_CHECK 12, S_DERIV 13..21, S_DER_CHECK 22, pass 1: S_BOUND_CHECK 23,
      // S_F_ISSUE 24, S_F_WAIT 25..54, S_F_CHECK 55, S_DF_ISSUE 56, S_DF_WAIT 57..86,
      // S_DF_CHECK 87, S_DIV_INIT 88, S_DIV_STEP 89..113, S_DIV_ROUND 114, S_DIV_CHECK 115,
      // S_SUB_SUM 116, S_SUB_ROUND 117, S_SUB_CHECK 118, S_UPDATE 119, S_STEP_CHECK 120,
      // pass 2 from 121; then S_RESULT (c - 1), S_DONE (c), idle after done
      pts[0] = 0;
      pts[1] = 1;
      pts[2] = 6;
      pts[3] = 11;
      pts[4] = 12;
      pts[5] = 13;
      pts[6] = 17;
      pts[7] = 21;
      pts[8] = 22;
      pts[9] = 23;
      pts[10] = 24;
      pts[11] = 25;
      pts[12] = 40;
      pts[13] = 54;
      pts[14] = 55;
      pts[15] = 56;
      pts[16] = 57;
      pts[17] = 70;
      pts[18] = 86;
      pts[19] = 87;
      pts[20] = 88;
      pts[21] = 89;
      pts[22] = 100;
      pts[23] = 113;
      pts[24] = 114;
      pts[25] = 115;
      pts[26] = 116;
      pts[27] = 117;
      pts[28] = 118;
      pts[29] = 119;
      pts[30] = 120;
      pts[31] = 121;
      pts[32] = 300;
      pts[33] = c - 1;
      pts[34] = c;
      pts[35] = c + 5;
      n = 0;
      for (j = 0; j < 36; j = j + 1) begin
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
