// modexp-specific test helpers, `include "modexp_tb.svh" inside the test module
// after tb_utils.svh. The test module declares clk, rst, start, din, dout,
// dout_valid, done, error and instantiates the DUT as `dut`.
//
// Timing (doc/design.md section 3): cycle 0 = the cycle in which start is sampled
// in S_IDLE, din bytes in cycles 1..12, dout_valid in cycles L-4..L-1, done in
// cycle L. All inputs change on the falling edge, all outputs are sampled there.
//
// Log lines (tb_utils.svh): every check names the operation in the notation of
// python/modexp_ref.py, e.g.
//   ok    5650000: basic[0] b=4 e=13 n=497: r: got 000001bd (445), expected 000001bd (445)

`ifndef MODEXP_TB_SVH
`define MODEXP_TB_SVH

localparam W        = 32;
localparam NBYTES   = W / 8;
localparam MAXV     = 1024;         // max vectors per file
localparam OP_LIMIT = 20000;        // cycles per operation before a timeout (bound: 6318)

reg [W-1:0] v_in  [0:3*MAXV-1];
reg [W:0]   v_exp [0:MAXV-1];
reg [31:0]  v_lat [0:MAXV-1];
reg [31:0]  v_cnt [0:0];
integer     nvec;

// reads genout/inputs/<set>_{in,exp,lat,cnt}.hex; the file name is built in a reg
// vector because ncverilog 15.20 rejects string variables as $readmemh file names
task automatic load_vectors(input string set);
  reg [8*256-1:0] fname;
  begin
    $sformat(fname, "genout/inputs/%s_cnt.hex", set);
    $readmemh(fname, v_cnt);
    nvec = v_cnt[0];
    if (nvec > MAXV) $fatal(1, "%s: %0d vectors, MAXV = %0d", set, nvec, MAXV);
    $sformat(fname, "genout/inputs/%s_in.hex", set);
    $readmemh(fname, v_in);
    $sformat(fname, "genout/inputs/%s_exp.hex", set);
    $readmemh(fname, v_exp);
    $sformat(fname, "genout/inputs/%s_lat.hex", set);
    $readmemh(fname, v_lat);
  end
endtask

// "b=.. e=.. n=..", the operands as in modexp_ref.py
function automatic string op_str(input [W-1:0] n, input [W-1:0] e, input [W-1:0] b);
  op_str = $sformatf("b=%0d e=%0d n=%0d", b, e, n);
endfunction

// reset for 3 cycles, released on a falling edge; checks the reset values
task automatic do_reset;
  begin
    @(negedge clk);
    rst = 1'b0;
    start = 1'b0;
    repeat (3) @(negedge clk);
    `CHECK_EQ("3 cycles in reset: dout_valid", dout_valid, 1'b0)
    `CHECK_EQ("3 cycles in reset: done", done, 1'b0)
    `CHECK_EQ("3 cycles in reset: error", error, 1'b0)
    `CHECK_EQ("3 cycles in reset: dout", dout, 8'h00)
`ifndef GATE
    `CHECK_EQ("3 cycles in reset: state (S_IDLE = 0)", dut.u_state_handler.state, 5'd0)
`endif
    rst = 1'b1;
  end
endtask

// One operation. busy_start > 0 pulses start for one cycle in that cycle (start
// while busy, must be ignored). din is random outside the 12 load cycles. Checks
// the output protocol: exactly NBYTES contiguous dout_valid cycles directly
// before the single done cycle. `tag` prefixes the log lines. Returns the
// collected result, error and latency.
task automatic run_op(input string tag, input [W-1:0] n, input [W-1:0] e, input [W-1:0] b,
                      input integer busy_start,
                      output reg [W-1:0] r, output reg err, output integer lat);
  integer cyc, nvalid, first_valid, last_valid;
  reg [3*W-1:0] sh;
  begin
    sh = {n, e, b};
    r = {W{1'b0}};
    nvalid = 0;
    first_valid = -1;
    last_valid = -1;
    @(negedge clk);
    start = 1'b1;
    din = 8'($urandom);
    cyc = 0;
    @(negedge clk);
    start = 1'b0;
    cyc = 1;
    while (!done && cyc < OP_LIMIT) begin
      if (cyc <= 3 * NBYTES) begin
        din = sh[3*W-1 -: 8];
        sh = sh << 8;
      end else
        din = 8'($urandom);
      start = (cyc == busy_start);
      @(negedge clk);
      cyc = cyc + 1;
      if (dout_valid) begin
        r = {r[W-9:0], dout};
        nvalid = nvalid + 1;
        if (first_valid < 0) first_valid = cyc;
        last_valid = cyc;
      end
    end
    start = 1'b0;
    lat = cyc;
    err = error;
    `CHECK($sformatf("%s: done in cycle %0d after start (limit %0d)", tag, cyc, OP_LIMIT),
           cyc < OP_LIMIT)
    `CHECK_EQ($sformatf("%s: dout_valid cycles (%0d..%0d)", tag, first_valid, last_valid),
              nvalid, NBYTES)
    `CHECK_EQ($sformatf("%s: last dout_valid cycle = done cycle - 1", tag), last_valid, cyc - 1)
    `CHECK_EQ($sformatf("%s: dout_valid in the done cycle", tag), dout_valid, 1'b0)
  end
endtask

// runs vector i of the loaded set and compares result, error flag and latency
// with the reference model (modexp_bit, modexp_cycles)
task automatic check_vector(input string set, input integer i, input integer busy_start);
  reg [W-1:0] r;
  reg         err;
  integer     lat;
  string      tag;
  begin
    tag = $sformatf("%s[%0d] %s", set, i, op_str(v_in[3*i], v_in[3*i+1], v_in[3*i+2]));
    if (busy_start > 0)
      tag = $sformatf("%s, start again in cycle %0d", tag, busy_start);
    run_op(tag, v_in[3*i], v_in[3*i+1], v_in[3*i+2], busy_start, r, err, lat);
    `CHECK_EQ($sformatf("%s: r", tag), r, v_exp[i][W-1:0])
    `CHECK_EQ($sformatf("%s: error", tag), err, v_exp[i][W])
    `CHECK_EQ($sformatf("%s: latency start..done (cycles)", tag), lat, v_lat[i])
  end
endtask

// all vectors of a set
task automatic check_set(input string set);
  integer i;
  begin
    load_vectors(set);
    $display("---- %s: %0d vectors ----", set, nvec);
    for (i = 0; i < nvec; i = i + 1)
      check_vector(set, i, 0);
  end
endtask

`endif
