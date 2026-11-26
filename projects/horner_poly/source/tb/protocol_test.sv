`timescale 1ns/1ps
// protocol: idle without x_valid, latency and busy of a single x, a full pipeline\n// (throughput, busy length), x with gaps of exactly one cycle, coefficient change after drain
module protocol_test;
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
    tb_finish("protocol_test");
  end

  localparam G = 64;                // vectors per group of the stream set (gen_vectors.py)

  integer i, out0, busy0;

  initial begin
    tb_dump("protocol_test");
    init_seed;
    do_reset;

    // idle: random x, no x_valid -> no output, busy low (monitor)
    for (i = 0; i < 2 * L + 5; i = i + 1) begin
      x = $urandom;
      @(negedge clk);
    end
    `CHECK_EQ($sformatf("idle %0d cycles with random x, x_valid = 0: outputs", 2 * L + 5), n_out, 0)

    // single x: one output exactly L cycles later, busy for L + 1 cycles
    load_vectors("basic");
    out0 = n_out;
    busy0 = busy_cycles;
    run_range(0, 0, 0);
    `CHECK_EQ("single x: outputs", n_out - out0, 1)
    `CHECK_EQ("single x: cycles from x_valid to y_valid", last_lat, L)
    `CHECK_EQ("single x: cycles with busy = 1", busy_cycles - busy0, L + 1)

    // full pipeline: G inputs back-to-back -> G outputs in G consecutive cycles,
    // busy for G + L cycles
    load_vectors("stream");
    out0 = n_out;
    busy0 = busy_cycles;
    first_out = -1;
    run_range(0, G - 1, 0);
    `CHECK_EQ($sformatf("%0d inputs back-to-back: outputs", G), n_out - out0, G)
    `CHECK_EQ($sformatf("%0d inputs back-to-back: cycles from first to last output", G),
              last_out - first_out + 1, G)
    `CHECK_EQ($sformatf("%0d inputs back-to-back: cycles with busy = 1", G), busy_cycles - busy0, G + L)

    // x_valid alternating 1, 0, 1, 0, ...: outputs alternate the same way
    // (vectors 0..15 again: the coefficients of group 0 are still applied)
    out0 = n_out;
    first_out = -1;
    for (i = 0; i < 16; i = i + 1) begin
      drive_x(i);
      x_valid = 1'b0;
      x = $urandom;
      @(negedge clk);
    end
    wait_idle;
    `CHECK_EQ("16 inputs, every second cycle: outputs", n_out - out0, 16)
    `CHECK_EQ("16 inputs, every second cycle: cycles from first to last output", last_out - first_out + 1, 31)

    // coefficients change after every vector (pipeline drained in between)
    run_set("basic", 0);

    check_protocol;
    tb_finish("protocol_test");
  end
endmodule
