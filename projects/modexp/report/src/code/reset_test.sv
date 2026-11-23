`timescale 1ns/1ps
// reset values; reset in every phase (load, check, compute, output, done) aborts\n// cleanly and the next operation is correct
module reset_test;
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
    #(PERIOD * 500000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("reset_test");
  end

  // start operation <i> of the basic set, assert reset in cycle <cycles> (>= 2,
  // cycle 0 = start cycle), check the reset values (do_reset), then run the same
  // operation completely
  task automatic abort_and_rerun(input integer i, input integer cycles);
    begin
      @(negedge clk);
      start = 1'b1;
      @(negedge clk);
      start = 1'b0;
      repeat (cycles - 2) begin
        din = 8'($urandom);
        @(negedge clk);
      end
      $display("---- reset in cycle %0d of basic[%0d] %s ----", cycles, i,
               op_str(v_in[3*i], v_in[3*i+1], v_in[3*i+2]));
      do_reset;
      check_vector("basic", i, 0);
    end
  endtask

  initial begin
    tb_dump("reset_test");
    // outputs during and after the power-on reset
    repeat (2) @(negedge clk);
    `CHECK_EQ("power-on, rst = 0: dout_valid", dout_valid, 1'b0)
    `CHECK_EQ("power-on, rst = 0: done", done, 1'b0)
    do_reset;
    load_vectors("basic");
    // basic[0]: 4^13 mod 497, latency 281 (dout_valid in cycles 277..280)
    abort_and_rerun(0, 3);          // S_LOAD_N
    abort_and_rerun(0, 7);          // S_LOAD_E
    abort_and_rerun(0, 11);         // S_LOAD_B
    abort_and_rerun(0, 13);         // S_CHECK
    abort_and_rerun(0, 20);         // S_MM_* of the reduction
    abort_and_rerun(0, 60);         // first square
    abort_and_rerun(0, 200);        // later square / multiply
    abort_and_rerun(0, 278);        // S_OUT, 2nd byte
    abort_and_rerun(0, 281);        // S_DONE
    // basic[9]: n = 1, error: reset after S_ERROR must clear the error flag
    check_vector("basic", 9, 0);
    `CHECK_EQ("after basic[9] (n = 1), idle: error held", error, 1'b1)
    do_reset;                       // checks error = 0
    abort_and_rerun(9, 15);         // S_OUT after S_ERROR
    // reset during a long operation, then a different one
    abort_and_rerun(5, 1500);
    tb_finish("reset_test");
  end
endmodule
