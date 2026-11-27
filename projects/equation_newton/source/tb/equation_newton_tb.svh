// equation_newton-specific test helpers, `include "equation_newton_tb.svh" inside the test
// module after the signal declarations (clk, rst, start, din, din_valid, root, status, iters,
// done, busy).
//
// Timing (doc/design.md section 3): inputs change on the falling edge, the monitor samples
// at the rising edge, i.e. the values of the cycle that ends there. cyc = index of the
// next rising edge (cycle) while the driver runs between two edges.
//
// Monitor (every test, every cycle, ports only, so it also runs on the netlists):
//   - busy = 1 exactly from the cycle after an accepted start (start while busy = 0) up to
//     and including the done cycle
//   - done only while busy, for exactly one cycle per run (busy drops right after it)
//   - root/status change only in a done cycle, iters never changes while idle
//   - done comes exactly C cycles after S_CHECK (C from <set>_cyc.hex, S_CHECK = the
//     cycle after the last load word)
// RTL only (`ifndef GATE): every state transition is one of the 37 of doc/design.md,
// taken transitions are counted (branch_test checks that all are hit), and the
// coefficient ports of horner_poly6 don't change while an evaluation is in flight, i.e.
// between two cycles that both have horner busy (its protocol: f and f' share the
// instance, COEF_SEL may only switch when it is empty).
//
// Log lines (tb_utils.svh), the vector in the notation of python/equation_newton_ref.py:
//   ok  ...: basic[0] a0..a6=c0000000 ... x0=3f800000 tol=358637bd bound=7f7fffff mi=ff:
//       {iters,status,root}: got ..., expected ...

`ifndef EQUATION_NEWTON_TB_SVH
`define EQUATION_NEWTON_TB_SVH

localparam W       = 32;
localparam NW      = 11;               // load words per vector
localparam MAXV    = 1024;             // max vectors per file
localparam MAXWAIT = 26000;            // > max latency 25035 (doc/design.md section 3)
localparam [W-1:0] QNAN = 32'h7fc00000;

reg [W-1:0]  v_in  [0:NW*MAXV-1];
reg [W+15:0] v_exp [0:MAXV-1];         // {iters[7:0], status[7:0], root[31:0]}
reg [15:0]   v_cyc [0:MAXV-1];
reg [31:0]   v_cnt [0:0];
integer      nvec;
string       cur_set = "none";

// monitor state
integer     cyc = 0;                   // rising edges since time 0
reg         run = 0;                   // expected busy of the current cycle
integer     n_done = 0;                // done pulses seen
integer     done_cyc = -1;             // cycle of the last done
integer     check_cyc = -1;            // S_CHECK cycle of the running vector (-1: not known)
integer     exp_lat = -1;              // its expected C
reg [W+15:0] out_q = 0;                // {iters, status, root} at the last done
reg [W-1:0] root_prev = 0;
reg [7:0]   status_prev = 0;
reg [7:0]   iters_prev = 0;
reg         idle_prev = 1;
integer     proto_errors = 0;
integer     seed = 1;
integer     noise = 0;                 // percent of random din_valid gaps / stray start pulses

task automatic proto_error(input string msg);
  begin
    proto_errors = proto_errors + 1;
    errors = errors + 1;
    $display("ERROR %0t: %s", $time, msg);
  end
endtask

always @(posedge clk) begin : monitor
  if (rst !== 1'b1) begin
    run = 1'b0;
    check_cyc = -1;
  end else begin
    if (busy !== run)
      proto_error($sformatf("cycle %0d: busy = %b, expected %b", cyc, busy, run));
    if (done === 1'b1) begin
      if (!run) proto_error($sformatf("cycle %0d: done while idle", cyc));
      if (check_cyc >= 0 && cyc - check_cyc != exp_lat)
        proto_error($sformatf("%s: done %0d cycles after S_CHECK, expected %0d",
                              cur_set, cyc - check_cyc, exp_lat));
      n_done = n_done + 1;
      done_cyc = cyc;
      out_q = {iters, status, root};
      check_cyc = -1;
    end else if (done !== 1'b0) begin
      proto_error($sformatf("cycle %0d: done = %b", cyc, done));
    end
    if (done !== 1'b1 && (root !== root_prev || status !== status_prev))
      proto_error($sformatf("cycle %0d: root/status changed without done (%h/%b -> %h/%b)",
                            cyc, root_prev, status_prev, root, status));
    if (!run && idle_prev && iters !== iters_prev)
      proto_error($sformatf("cycle %0d: iters changed while idle (%0d -> %0d)", cyc, iters_prev, iters));
    idle_prev = !run;
    // next cycle
    if (done === 1'b1) run = 1'b0;
    else if (!run && start === 1'b1) run = 1'b1;
  end
  root_prev = root;
  status_prev = status;
  iters_prev = iters;
  cyc = cyc + 1;
end

`ifndef GATE
// ---------------------------------------------------------------- RTL-only monitor
localparam NS = 23;
localparam NT = 37;                    // transitions of doc/design.md section 9
integer trans_cnt [0:NS-1][0:NS-1];
reg [4:0] st_prev = 0;
reg [W-1:0] coef_prev [0:6];
reg       h_busy_prev = 0;

// the 37 transitions of doc/design.md section 8 (codes of section 9)
function automatic bit legal(input integer f, input integer t);
  begin
    case (f)
      0:  legal = (t == 0  || t == 1);                      // S_IDLE: start
      1:  legal = (t == 1  || t == 2);                      // S_LOAD: word loop
      2:  legal = (t == 21 || t == 3);                      // S_CHECK: invalid
      3:  legal = (t == 3  || t == 4);                      // S_DERIV: der_last
      4:  legal = (t == 21 || t == 5);                      // S_DER_CHECK: dovf
      5:  legal = (t == 21 || t == 6);                      // S_BOUND_CHECK: diverged
      6:  legal = (t == 7);                                 // S_F_ISSUE
      7:  legal = (t == 7  || t == 8);                      // S_F_WAIT: y_valid
      8:  legal = (t == 21 || t == 9);                      // S_F_CHECK: ovf / zero / maxiter
      9:  legal = (t == 10);                                // S_DF_ISSUE
      10: legal = (t == 10 || t == 11);                     // S_DF_WAIT: y_valid
      11: legal = (t == 21 || t == 12);                     // S_DF_CHECK: ovf / zero
      12: legal = (t == 13);                                // S_DIV_INIT
      13: legal = (t == 13 || t == 14);                     // S_DIV_STEP: div_last
      14: legal = (t == 15);                                // S_DIV_ROUND
      15: legal = (t == 21 || t == 16);                     // S_DIV_CHECK: q_ovf
      16: legal = (t == 17);                                // S_SUB_SUM
      17: legal = (t == 18);                                // S_SUB_ROUND
      18: legal = (t == 21 || t == 19);                     // S_SUB_CHECK: s_ovf
      19: legal = (t == 20);                                // S_UPDATE
      20: legal = (t == 21 || t == 5);                      // S_STEP_CHECK: converged / stalled
      21: legal = (t == 22);                                // S_RESULT
      22: legal = (t == 0);                                 // S_DONE
      default: legal = 0;
    endcase
  end
endfunction

initial begin : init_trans
  integer f, t;
  for (f = 0; f < NS; f = f + 1)
    for (t = 0; t < NS; t = t + 1) trans_cnt[f][t] = 0;
end

always @(posedge clk) begin : rtl_monitor
  integer k;
  reg [4:0] st;
  reg [W-1:0] c [0:6];
  #1;                                  // after the state register has loaded
  st = dut.u_state_handler.state;
  if (rst === 1'b1) begin
    if (!legal(st_prev, st))
      proto_error($sformatf("illegal state transition %0d -> %0d", st_prev, st));
    else
      trans_cnt[st_prev][st] = trans_cnt[st_prev][st] + 1;
    // the coefficient ports of horner_poly6 (after the C/D select)
    c[0] = dut.ha0; c[1] = dut.ha1; c[2] = dut.ha2; c[3] = dut.ha3;
    c[4] = dut.ha4; c[5] = dut.ha5; c[6] = dut.ha6;
    // an evaluation spans the edge only if horner is busy before and after it; a change into
    // the issue cycle itself (busy only by the new x_valid, idle before) is allowed
    if (h_busy_prev && dut.h_busy === 1'b1)
      for (k = 0; k < 7; k = k + 1)
        if (c[k] !== coef_prev[k])
          proto_error($sformatf("horner coefficient a%0d changed while horner_poly6 is busy", k));
    for (k = 0; k < 7; k = k + 1) coef_prev[k] = c[k];
  end
  h_busy_prev = (rst === 1'b1) && dut.h_busy === 1'b1;
  st_prev = (rst === 1'b1) ? st : 5'd0;
end

// number of legal transitions taken at least once; prints the missing ones
function automatic integer trans_hit(input bit show);
  integer f, t, n;
  begin
    n = 0;
    for (f = 0; f < NS; f = f + 1)
      for (t = 0; t < NS; t = t + 1)
        if (legal(f, t)) begin
          if (trans_cnt[f][t] > 0) n = n + 1;
          else if (show) $display("transition %0d -> %0d never taken", f, t);
        end
    trans_hit = n;
  end
endfunction
`endif

// ---------------------------------------------------------------- vectors
// reads genout/inputs/<set>_{in,exp,cyc,cnt}.hex (relative to sim/); the file name is built in a
// reg vector because ncverilog 15.20 rejects string variables as $readmemh file names
task automatic load_vectors(input string set);
  reg [8*256-1:0] fname;
  begin
    $sformat(fname, "genout/inputs/%s_cnt.hex", set);
    v_cnt[0] = 'x;
    $readmemh(fname, v_cnt);
    // a missing or empty vector set must not pass with zero checks
    if ($isunknown(v_cnt[0]) || v_cnt[0] == 0) $fatal(1, "%0s: no vectors, run make vectors", fname);
    nvec = v_cnt[0];
    if (nvec > MAXV) $fatal(1, "%s: %0d vectors, MAXV = %0d", set, nvec, MAXV);
    $sformat(fname, "genout/inputs/%s_in.hex", set);
    $readmemh(fname, v_in);
    $sformat(fname, "genout/inputs/%s_exp.hex", set);
    $readmemh(fname, v_exp);
    $sformat(fname, "genout/inputs/%s_cyc.hex", set);
    $readmemh(fname, v_cyc);
    cur_set = set;
  end
endtask

// "a0..a6=.. x0=.. tol=.. bound=.. mi=.." of vector i of the loaded set
function automatic string vec_str(input integer i);
  integer k;
  string s;
  begin
    s = "a0..a6=";
    for (k = 0; k < 7; k = k + 1) s = {s, $sformatf("%h ", v_in[i*NW+k])};
    vec_str = {s, $sformatf("x0=%h tol=%h bound=%h mi=%0h", v_in[i*NW+7], v_in[i*NW+8],
                            v_in[i*NW+9], v_in[i*NW+10][7:0])};
  end
endfunction

task automatic init_seed;
  integer dummy;
  begin
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    dummy = $urandom(seed);
  end
endtask

function automatic bit chance(input integer percent);
  chance = ($urandom % 100) < percent;
endfunction

// one idle/gap cycle: din_valid = 0, garbage on din; with noise also stray start pulses
// (ignored while busy) and din_valid pulses outside S_LOAD
task automatic idle_cycle(input bit allow_start, input bit allow_valid);
  begin
    din = $urandom;
    din_valid = allow_valid && noise > 0 && chance(noise);
    start = allow_start && noise > 0 && chance(noise);
    @(negedge clk);
  end
endtask

// reset for 3 cycles, released on a falling edge; checks the reset values
task automatic do_reset;
  begin
    @(negedge clk);
    rst = 1'b0;
    start = 1'b0;
    din_valid = 1'b0;
    din = 0;
    repeat (3) @(negedge clk);
    `CHECK_EQ("in reset: {busy, done}", {busy, done}, 2'b00)
    `CHECK_EQ("in reset: {iters, status, root}", {iters, status, root}, {(W+16){1'b0}})
    rst = 1'b1;
    @(negedge clk);
  end
endtask

// start, the 11 load words (with random gaps if noise > 0), returns at the falling edge after
// the last word; sets check_cyc / exp_lat for the latency check of the monitor
task automatic start_vec(input integer i);
  integer k;
  begin
    if (busy !== 1'b0) proto_error("start_vec: DUT busy");
    din = $urandom;
    din_valid = noise > 0 && chance(noise);      // ignored in S_IDLE
    start = 1'b1;
    @(negedge clk);
    start = 1'b0;
    for (k = 0; k < NW; k = k + 1) begin
      while (noise > 0 && chance(noise)) idle_cycle(1, 0);
      din = v_in[i*NW+k];
      din_valid = 1'b1;
      start = noise > 0 && chance(noise);        // ignored while busy
      if (k == NW - 1) begin
        check_cyc = cyc + 1;                     // S_CHECK follows the cycle of the last word
        exp_lat = v_cyc[i];
      end
      @(negedge clk);
    end
    din_valid = 1'b0;
    start = 1'b0;
    din = $urandom;
  end
endtask

// waits for done (falling edge after it), max. MAXWAIT cycles
task automatic wait_done;
  integer n, t;
  begin
    n = n_done;
    t = 0;
    while (n_done == n && t < MAXWAIT) begin
      idle_cycle(1, 1);
      t = t + 1;
    end
    if (n_done == n) proto_error($sformatf("no done within %0d cycles", MAXWAIT));
  end
endtask

// one complete run of vector i, checks {iters, status, root} and the latency (monitor)
task automatic run_vec(input integer i);
  begin
    start_vec(i);
    wait_done;
    `CHECK_EQ($sformatf("%s[%0d] %s: {iters,status,root}", cur_set, i, vec_str(i)), out_q, v_exp[i])
  end
endtask

// all vectors of a set; idle cycles between runs (0 = start right in the cycle after done's
// successor S_IDLE), outputs must hold during them (monitor)
task automatic run_set(input string set, input integer max_idle);
  integer i, k;
  begin
    load_vectors(set);
    for (i = 0; i < nvec; i = i + 1) begin
      run_vec(i);
      for (k = 0; k < (max_idle > 0 ? $urandom % (max_idle + 1) : 0); k = k + 1) idle_cycle(0, 1);
    end
  end
endtask

task automatic check_protocol;
  begin
    `CHECK_EQ("protocol errors (busy, done, output hold, latency)", proto_errors, 0)
  end
endtask

`endif
