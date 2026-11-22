`timescale 1ns/1ps
// handshake: idle behavior, start while busy ignored, done one cycle, back-to-back\n// operations, error flag lifetime, start held high
module protocol_test;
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
    tb_finish("protocol_test");
  end

  reg [W-1:0] r;
  reg         err;
  integer     lat, c, nact;
  reg [3*W-1:0] sh;

  initial begin
    tb_dump("protocol_test");
    do_reset;
    load_vectors("basic");

    // idle: no start -> no activity, random din ignored
    $display("---- idle ----");
    nact = 0;
    for (c = 0; c < 30; c = c + 1) begin
      din = 8'($urandom);
      @(negedge clk);
      nact = nact + dout_valid + done;
    end
    `CHECK_EQ("30 idle cycles, random din, no start: cycles with dout_valid or done", nact, 0)

    $display("---- start while busy ----");
    // start while busy (load, compute, output, done) is ignored:
    // result and latency of basic[0] (latency 281) are unchanged
    check_vector("basic", 0, 5);    // during S_LOAD_N
    check_vector("basic", 0, 12);   // last load cycle
    check_vector("basic", 0, 100);  // compute
    check_vector("basic", 0, 278);  // S_OUT

    // done is exactly one cycle wide; start in the S_DONE cycle is ignored
    $display("---- done width, start in S_DONE ----");
    run_op({"basic[0] ", op_str(v_in[0], v_in[1], v_in[2])}, v_in[0], v_in[1], v_in[2],
           0, r, err, lat);
    `CHECK_EQ("basic[0]: r", r, v_exp[0][W-1:0])
    start = 1'b1;                   // sampled at the end of S_DONE
    @(negedge clk);
    start = 1'b0;
    `CHECK_EQ("cycle after done: done", done, 1'b0)
    nact = 0;
    for (c = 0; c < 30; c = c + 1) begin
      @(negedge clk);
      nact = nact + dout_valid + done;
    end
    `CHECK_EQ("start in S_DONE ignored: cycles with dout_valid or done in the next 30", nact, 0)

    $display("---- back-to-back ----");
    // back-to-back: start in the first S_IDLE cycle after done
    for (c = 0; c < 11; c = c + 1)
      check_vector("basic", c, 0);

    $display("---- error flag lifetime ----");
    // error flag: held after the operation, cleared by the next valid operation
    check_vector("basic", 10, 0);   // n = 0
    repeat (20) @(negedge clk);
    `CHECK_EQ("20 idle cycles after basic[10] (n = 0): error held", error, 1'b1)
    check_vector("basic", 0, 0);    // checks error = 0 at done
    `CHECK_EQ("idle after basic[0] (n = 497): error", error, 1'b0)

    $display("---- start held high ----");
    // start held high for several cycles: only the first cycle in S_IDLE counts
    sh = {v_in[0], v_in[1], v_in[2]};
    @(negedge clk);
    start = 1'b1;                   // cycle 0
    for (c = 1; c <= 12; c = c + 1) begin
      @(negedge clk);
      start = (c <= 3);             // still high in cycles 1..3
      din = sh[3*W-1 -: 8];
      sh = sh << 8;
    end
    start = 1'b0;
    lat = 12;
    r = 0;
    while (!done && lat < OP_LIMIT) begin
      @(negedge clk);
      lat = lat + 1;
      if (dout_valid) r = {r[W-9:0], dout};
    end
    `CHECK_EQ({"basic[0] ", op_str(v_in[0], v_in[1], v_in[2]), ", start high in cycles 0..3: r"},
              r, v_exp[0][W-1:0])
    `CHECK_EQ({"basic[0] ", op_str(v_in[0], v_in[1], v_in[2]), ", start high in cycles 0..3: latency"},
              lat, v_lat[0])

    tb_finish("protocol_test");
  end
endmodule
