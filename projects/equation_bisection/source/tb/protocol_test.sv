`timescale 1ns/1ps
// interface protocol: din_valid gaps with garbage on din, stray start pulses while busy and
// din_valid outside S_LOAD (ignored), back-to-back runs (start in the S_IDLE cycle right
// after done), outputs held while idle, start held high over several cycles. The monitor
// checks busy, done, output hold and the latency for every run.
module protocol_test;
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
    #(PERIOD * 400000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("protocol_test");
  end

  initial begin
    tb_dump("protocol_test");
    init_seed;
    do_reset;
    // gaps and stray signals, 30 % and 70 % of the cycles
    noise = 30;
    run_set("basic", 4);
    noise = 70;
    run_set("branch", 4);
    noise = 0;
    // back-to-back: the next start in the first S_IDLE cycle after done
    run_set("branch", 0);
    `CHECK("back-to-back runs: no idle cycle between done and the next busy (monitor)", proto_errors == 0)
    // outputs hold for 50 idle cycles with garbage on din and din_valid pulses
    load_vectors("basic");
    run_vec(0);
    noise = 50;
    repeat (50) idle_cycle(0, 1);
    noise = 0;
    `CHECK_EQ("50 idle cycles after done: {iters,status,root} unchanged", {iters, status, root}, out_q)
    `CHECK_EQ("idle: {busy, done}", {busy, done}, 2'b00)
    // start held high for 3 cycles: only the first one starts a run, the rest is ignored
    din = v_in[0];
    start = 1'b1;
    @(negedge clk);
    `CHECK_EQ("cycle after start: busy", busy, 1'b1)
    din_valid = 1'b1;                    // word 0 together with the still-high start
    @(negedge clk);
    din = v_in[1];
    @(negedge clk);
    start = 1'b0;
    begin : rest_words
      integer k;
      for (k = 2; k < NW; k = k + 1) begin
        din = v_in[k];
        if (k == NW - 1) begin
          check_cyc = cyc + 1;
          exp_lat = v_cyc[0];
        end
        @(negedge clk);
      end
    end
    din_valid = 1'b0;
    wait_done;
    `CHECK_EQ($sformatf("start held 3 cycles, basic[0] %s: {iters,status,root}", vec_str(0)), out_q, v_exp[0])
    check_protocol;
    tb_finish("protocol_test");
  end
endmodule
