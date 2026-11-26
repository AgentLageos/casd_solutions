`timescale 1ns/1ps
// reset: reset values; asynchronous reset with 1, 2, L/2, L-1, L, L+3 inputs in flight and\n// during the drain; afterwards no stale y_valid and the next evaluations are correct
module reset_test;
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
    tb_finish("reset_test");
  end

  integer i, j, n_off, out0;
  integer offs [0:6];

  // asynchronous reset a quarter cycle after a falling edge, held for 2 cycles
  task automatic pulse_reset(input string what);
    begin
      #(PERIOD / 4);
      rst = 1'b0;
      x_valid = 1'b0;
      #1;
      `CHECK_EQ($sformatf("%s: y_valid right after rst = 0 (asynchronous)", what), y_valid, 1'b0)
      `CHECK_EQ($sformatf("%s: busy right after rst = 0 (asynchronous)", what), busy, 1'b0)
      @(negedge clk);
      @(negedge clk);
      rst = 1'b1;
    end
  endtask

  // after a reset: 2L+3 idle cycles without any output, then 10 correct evaluations
  task automatic check_after_reset(input string what);
    begin
      out0 = n_out;
      for (j = 0; j < 2 * L + 3; j = j + 1) begin
        x = $urandom;
        @(negedge clk);
      end
      `CHECK_EQ($sformatf("%s: outputs in %0d idle cycles after the reset", what, 2 * L + 3), n_out - out0, 0)
      run_range(0, 9, 0);
      `CHECK_EQ($sformatf("%s: outputs of 10 evaluations after the reset", what), n_out - out0, 10)
    end
  endtask

  initial begin
    tb_dump("reset_test");
    init_seed;
    do_reset;
    load_vectors("stream");

    offs[0] = 1; offs[1] = 2; offs[2] = L / 2; offs[3] = L - 1; offs[4] = L; offs[5] = L + 3;
    for (i = 0; i < 6; i = i + 1) begin
      n_off = offs[i] < 1 ? i + 1 : offs[i];
      for (j = 0; j < N + 1; j = j + 1) a[j] = v_in[1 + j];
      for (j = 0; j < n_off; j = j + 1) drive_x(j);
      pulse_reset($sformatf("reset after %0d inputs back-to-back", n_off));
      check_after_reset($sformatf("reset after %0d inputs", n_off));
    end

    // reset while draining: 5 inputs, then L/2 idle cycles, then reset
    for (j = 0; j < 5; j = j + 1) drive_x(j);
    x_valid = 1'b0;
    repeat (L / 2) @(negedge clk);
    pulse_reset("reset while draining");
    check_after_reset("reset while draining");

    check_protocol;
    tb_finish("reset_test");
  end
endmodule
