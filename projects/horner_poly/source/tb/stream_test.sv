`timescale 1ns/1ps
// streaming: one x per cycle with shared coefficients (stream set), full throughput per group,\n// then the same vectors with random idle cycles between the inputs (+seed=<n>)
module stream_test;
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
    tb_finish("stream_test");
  end

  localparam G = 64;                // vectors per group of the stream set (gen_vectors.py)

  integer g, out0;

  initial begin
    tb_dump("stream_test");
    tb_ok_max = 60;
    init_seed;
    do_reset;
    load_vectors("stream");
    for (g = 0; g < nvec / G; g = g + 1) begin
      out0 = n_out;
      first_out = -1;
      run_range(g * G, g * G + G - 1, 0);
      `CHECK_EQ($sformatf("stream group %0d back-to-back: outputs", g), n_out - out0, G)
      `CHECK_EQ($sformatf("stream group %0d back-to-back: cycles from first to last output", g),
                last_out - first_out + 1, G)
    end
    run_set("stream", 30);
    run_set("stream", 70);
    check_protocol;
    tb_finish("stream_test");
  end
endmodule
