// horner_poly-specific test helpers, `include "horner_poly_tb.svh" inside the test module
// after the signal declarations (clk, rst, x_valid, x, a[0:N], y_valid, y, overflow,
// invalid, busy) and after horner_poly_params.svh (N, W, L, QNAN).
//
// Timing (doc/design.md section 3): inputs change on the falling edge. The monitor
// samples at the rising edge, i.e. the values of the cycle that ends there. An x with
// x_valid in cycle c must come out with y_valid in cycle c + L, outputs never come
// without an input. busy must be x_valid or "an evaluation in flight" in every cycle.
//
// Scoreboard: the driver puts the expected {invalid, overflow, y} of the current x into
// cur_exp; the monitor pushes it in the x_valid cycle and compares it in the y_valid
// cycle. Reset drops everything in flight (no outputs expected for it).
//
// Log lines (tb_utils.svh), the vector in the notation of python/horner_poly_ref.py:
//   ok    365000: basic[0] x=40000000 a0..a6=3f800000 ...: {invalid,overflow,y}: got ...

`ifndef HORNER_POLY_TB_SVH
`define HORNER_POLY_TB_SVH

localparam MAXV = 4096;             // max vectors per file
localparam QMAX = 4 * L + 16;       // scoreboard entries, > evaluations in flight

reg [W-1:0] v_in  [0:(N+2)*MAXV-1];
reg [W+1:0] v_exp [0:MAXV-1];
reg [31:0]  v_cnt [0:0];
integer     nvec;
string      cur_set = "none";

// scoreboard and monitor state
reg [W+1:0] cur_exp = 0;            // expected result of the x driven now
integer     cur_idx = 0;            // its vector index
reg [W+1:0] sb_exp [0:QMAX-1];
integer     sb_cyc [0:QMAX-1];
integer     sb_idx [0:QMAX-1];
integer     sb_wr = 0, sb_rd = 0;   // pushed / popped entries
integer     cyc = 0;                // cycle counter (rising edges out of reset)
integer     n_out = 0;              // outputs seen
integer     first_out = -1;         // cycle of the first output since a test set it to -1
integer     last_out = 0, last_lat = 0;
integer     busy_cycles = 0;        // cycles with busy = 1
integer     proto_errors = 0;       // busy / latency / unexpected y_valid
integer     seed = 1;

// "x=.. a0..aN=.." of vector i of the loaded set
function automatic string vec_str(input integer i);
  integer k;
  string s;
  begin
    s = $sformatf("x=%h a0..a%0d=", v_in[i*(N+2)], N);
    for (k = 0; k <= N; k = k + 1) s = {s, $sformatf("%h%s", v_in[i*(N+2)+1+k], k < N ? " " : "")};
    vec_str = s;
  end
endfunction

task automatic proto_error(input string msg);
  begin
    proto_errors = proto_errors + 1;
    errors = errors + 1;
    $display("ERROR %0t: %s", $time, msg);
  end
endtask

always @(posedge clk) begin : monitor
  integer inflight, k;
  if (rst !== 1'b1) begin
    sb_rd = sb_wr;                  // reset: evaluations in flight are dropped
  end else begin
    inflight = sb_wr - sb_rd;
    if (busy !== (x_valid === 1'b1 || inflight > 0))
      proto_error($sformatf("busy = %b, expected %b (x_valid = %b, %0d in flight)",
                            busy, x_valid === 1'b1 || inflight > 0, x_valid, inflight));
    if (busy === 1'b1) busy_cycles = busy_cycles + 1;
    if (x_valid === 1'b1) begin
      k = sb_wr % QMAX;
      sb_exp[k] = cur_exp;
      sb_cyc[k] = cyc;
      sb_idx[k] = cur_idx;
      sb_wr = sb_wr + 1;
    end
    if (y_valid === 1'b1) begin
      if (sb_rd == sb_wr) begin
        proto_error("y_valid without an input in flight");
      end else begin
        k = sb_rd % QMAX;
        `CHECK_EQ($sformatf("%s[%0d] %s: {invalid,overflow,y}", cur_set, sb_idx[k], vec_str(sb_idx[k])),
                  {invalid, overflow, y}, sb_exp[k])
        last_lat = cyc - sb_cyc[k];
        if (last_lat != L)
          proto_error($sformatf("%s[%0d]: y_valid %0d cycles after x_valid, expected L = %0d",
                                cur_set, sb_idx[k], last_lat, L));
        if (first_out < 0) first_out = cyc;
        last_out = cyc;
        n_out = n_out + 1;
        sb_rd = sb_rd + 1;
      end
    end else if (y_valid !== 1'b0) begin
      proto_error($sformatf("y_valid = %b", y_valid));
    end
    cyc = cyc + 1;
  end
end

// reads inputs/<set>_{in,exp,cnt}.hex relative to the run dir sim/genout/<variant>/; the file name is built in a reg vector
// because ncverilog 15.20 rejects string variables as $readmemh file names
task automatic load_vectors(input string set);
  reg [8*256-1:0] fname;
  begin
    $sformat(fname, "inputs/%s_cnt.hex", set);
    v_cnt[0] = 'x;
    $readmemh(fname, v_cnt);
    // a missing or empty vector set must not pass with zero checks
    if ($isunknown(v_cnt[0]) || v_cnt[0] == 0) $fatal(1, "%0s: no vectors, run make vectors", fname);
    nvec = v_cnt[0];
    if (nvec > MAXV) $fatal(1, "%s: %0d vectors, MAXV = %0d", set, nvec, MAXV);
    $sformat(fname, "inputs/%s_in.hex", set);
    $readmemh(fname, v_in);
    $sformat(fname, "inputs/%s_exp.hex", set);
    $readmemh(fname, v_exp);
    cur_set = set;
  end
endtask

// random stimulus (gaps, garbage x) from +seed=<n>, default 1
task automatic init_seed;
  integer dummy;
  begin
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    dummy = $urandom(seed);
  end
endtask

// all coefficient ports and x to v
task automatic set_inputs(input [W-1:0] v);
  integer k;
  begin
    x = v;
    for (k = 0; k <= N; k = k + 1) a[k] = v;
  end
endtask

// reset for 3 cycles, released on a falling edge; checks the reset values. Inputs 0,
// so the combinational output part sees f(0) = +0 with valid coefficients.
task automatic do_reset;
  begin
    @(negedge clk);
    rst = 1'b0;
    x_valid = 1'b0;
    set_inputs({W{1'b0}});
    repeat (3) @(negedge clk);
    `CHECK_EQ("3 cycles in reset: y_valid", y_valid, 1'b0)
    `CHECK_EQ("3 cycles in reset: busy", busy, 1'b0)
    `CHECK_EQ("3 cycles in reset: y", y, {W{1'b0}})
    `CHECK_EQ("3 cycles in reset: overflow", overflow, 1'b0)
    `CHECK_EQ("3 cycles in reset: invalid", invalid, 1'b0)
    rst = 1'b1;
  end
endtask

// stop input and wait (falling edges) until nothing is in flight
task automatic wait_idle;
  integer guard;
  begin
    x_valid = 1'b0;
    guard = 0;
    @(negedge clk);
    while ((busy !== 1'b0 || sb_rd != sb_wr) && guard < 4 * L + 10) begin
      @(negedge clk);
      guard = guard + 1;
    end
    if (guard >= 4 * L + 10) proto_error("pipeline does not drain");
  end
endtask

// Drives vector i (x and expected result) for one cycle with x_valid; the caller is
// right after a falling edge and the coefficients are already applied.
task automatic drive_x(input integer i);
  begin
    x = v_in[i*(N+2)];
    cur_exp = v_exp[i];
    cur_idx = i;
    x_valid = 1'b1;
    @(negedge clk);
  end
endtask

// Runs vectors first..last of the loaded set, one x per cycle. gap_pct > 0 inserts
// idle cycles (x_valid = 0, random x) with that probability before each x. When the
// coefficients of a vector differ from the applied ones, the input stops and the
// pipeline drains first (coefficients must be stable while busy).
task automatic run_range(input integer first, input integer last, input integer gap_pct);
  integer i, k;
  reg same;
  begin
    for (i = first; i <= last; i = i + 1) begin
      same = (i > first);
      for (k = 0; k <= N; k = k + 1)
        if (v_in[i*(N+2)+1+k] !== a[k]) same = 1'b0;
      if (!same) begin
        wait_idle;
        for (k = 0; k <= N; k = k + 1) a[k] = v_in[i*(N+2)+1+k];
      end
      while (gap_pct > 0 && ($urandom % 100) < gap_pct) begin
        x_valid = 1'b0;
        x = $urandom;
        @(negedge clk);
      end
      drive_x(i);
    end
    x_valid = 1'b0;
    x = $urandom;
    wait_idle;
  end
endtask

// whole vector set, then: every input produced exactly one output
task automatic run_set(input string set, input integer gap_pct);
  integer out0;
  begin
    load_vectors(set);
    out0 = n_out;
    run_range(0, nvec - 1, gap_pct);
    `CHECK_EQ($sformatf("%s (gaps %0d %%): outputs for %0d inputs", set, gap_pct, nvec), n_out - out0, nvec)
  end
endtask

// end of test: no busy/latency/protocol error in any cycle
task automatic check_protocol;
  begin
    `CHECK_EQ($sformatf("busy, latency L = %0d and no y_valid without input in all %0d cycles: protocol errors",
                        L, cyc), proto_errors, 0)
    `CHECK_EQ("scoreboard empty at the end: evaluations in flight", sb_wr - sb_rd, 0)
  end
endtask

`endif
