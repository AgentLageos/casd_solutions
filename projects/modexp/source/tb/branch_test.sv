`timescale 1ns/1ps
// every FSM branch in both directions (vectors: gen_vectors.py branch); at RTL\n// level additionally every edge of doc/fsm/modexp_fsm.dot taken and no other
module branch_test;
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
    tb_finish("branch_test");
  end

`ifndef GATE
  // FSM transition coverage at RTL level. State codes as in doc/design.md section 9
  // (modexp_state_handler). seen[from*32+to] counts every taken transition.
  localparam S_IDLE = 0,  S_LOAD_N = 1,   S_LOAD_E = 2,    S_LOAD_B = 3,    S_CHECK = 4,
             S_ERROR = 5, S_RED_INIT = 6, S_MM_DBL = 7,    S_MM_ADD = 8,    S_MM_SUB = 9,
             S_RED_DONE = 10, S_EXP_SCAN = 11, S_RES_ONE = 12, S_EXP_INIT = 13,
             S_SQ_INIT = 14,  S_SQ_DONE = 15,  S_MUL_INIT = 16, S_MUL_DONE = 17,
             S_EXP_NEXT = 18, S_OUT = 19, S_DONE = 20;
  localparam NT = 39;
  integer seen [0:1023];
  integer exp_from [0:NT-1];
  integer exp_to   [0:NT-1];
  reg [4:0] prev_state = 0;
  reg [4:0] cur_state;
  reg       rst_d = 0;
  integer i, j, k;
  reg legal;

  task automatic t(input integer idx, input integer f, input integer to);
    begin
      exp_from[idx] = f;
      exp_to[idx] = to;
    end
  endtask

  initial begin
    for (i = 0; i < 1024; i = i + 1) seen[i] = 0;
    // every edge of doc/fsm/modexp_fsm.dot
    t( 0, S_IDLE, S_IDLE);         t( 1, S_IDLE, S_LOAD_N);
    t( 2, S_LOAD_N, S_LOAD_N);     t( 3, S_LOAD_N, S_LOAD_E);
    t( 4, S_LOAD_E, S_LOAD_E);     t( 5, S_LOAD_E, S_LOAD_B);
    t( 6, S_LOAD_B, S_LOAD_B);     t( 7, S_LOAD_B, S_CHECK);
    t( 8, S_CHECK, S_ERROR);       t( 9, S_CHECK, S_RED_INIT);
    t(10, S_ERROR, S_OUT);         t(11, S_RED_INIT, S_MM_DBL);
    t(12, S_MM_DBL, S_MM_ADD);     t(13, S_MM_DBL, S_MM_DBL);
    t(14, S_MM_ADD, S_MM_SUB);     t(15, S_MM_SUB, S_MM_DBL);
    t(16, S_MM_DBL, S_RED_DONE);   t(17, S_MM_SUB, S_RED_DONE);
    t(18, S_MM_DBL, S_SQ_DONE);    t(19, S_MM_SUB, S_SQ_DONE);
    t(20, S_MM_DBL, S_MUL_DONE);   t(21, S_MM_SUB, S_MUL_DONE);
    t(22, S_RED_DONE, S_EXP_SCAN); t(23, S_EXP_SCAN, S_EXP_SCAN);
    t(24, S_EXP_SCAN, S_EXP_INIT); t(25, S_EXP_SCAN, S_RES_ONE);
    t(26, S_RES_ONE, S_OUT);       t(27, S_EXP_INIT, S_SQ_INIT);
    t(28, S_EXP_INIT, S_OUT);      t(29, S_SQ_INIT, S_MM_DBL);
    t(30, S_SQ_DONE, S_MUL_INIT);  t(31, S_SQ_DONE, S_EXP_NEXT);
    t(32, S_MUL_INIT, S_MM_DBL);   t(33, S_MUL_DONE, S_EXP_NEXT);
    t(34, S_EXP_NEXT, S_SQ_INIT);  t(35, S_EXP_NEXT, S_OUT);
    t(36, S_OUT, S_OUT);           t(37, S_OUT, S_DONE);
    t(38, S_DONE, S_IDLE);
  end

  // record transitions while out of reset, sampled on the falling edge (the state
  // register is stable there)
  always @(negedge clk) begin
    cur_state = dut.u_state_handler.state;
    if (rst && rst_d)
      seen[prev_state * 32 + cur_state] = seen[prev_state * 32 + cur_state] + 1;
    prev_state = cur_state;
    rst_d = rst;
  end

  function automatic string sname(input integer s);
    case (s)
      S_IDLE: sname = "S_IDLE";         S_LOAD_N: sname = "S_LOAD_N";
      S_LOAD_E: sname = "S_LOAD_E";     S_LOAD_B: sname = "S_LOAD_B";
      S_CHECK: sname = "S_CHECK";       S_ERROR: sname = "S_ERROR";
      S_RED_INIT: sname = "S_RED_INIT"; S_MM_DBL: sname = "S_MM_DBL";
      S_MM_ADD: sname = "S_MM_ADD";     S_MM_SUB: sname = "S_MM_SUB";
      S_RED_DONE: sname = "S_RED_DONE"; S_EXP_SCAN: sname = "S_EXP_SCAN";
      S_RES_ONE: sname = "S_RES_ONE";   S_EXP_INIT: sname = "S_EXP_INIT";
      S_SQ_INIT: sname = "S_SQ_INIT";   S_SQ_DONE: sname = "S_SQ_DONE";
      S_MUL_INIT: sname = "S_MUL_INIT"; S_MUL_DONE: sname = "S_MUL_DONE";
      S_EXP_NEXT: sname = "S_EXP_NEXT"; S_OUT: sname = "S_OUT";
      S_DONE: sname = "S_DONE";
      default: sname = $sformatf("undefined state %0d", s);
    endcase
  endfunction

  task automatic check_transitions;
    begin
      for (k = 0; k < NT; k = k + 1) begin
        `CHECK($sformatf("FSM edge %s -> %s taken (%0d times)", sname(exp_from[k]),
                         sname(exp_to[k]), seen[exp_from[k] * 32 + exp_to[k]]),
               seen[exp_from[k] * 32 + exp_to[k]] > 0)
      end
      // no transition outside the state graph
      for (i = 0; i < 32; i = i + 1)
        for (j = 0; j < 32; j = j + 1)
          if (seen[i * 32 + j] > 0) begin
            legal = 1'b0;
            for (k = 0; k < NT; k = k + 1)
              if (exp_from[k] == i && exp_to[k] == j) legal = 1'b1;
            `CHECK($sformatf("transition %s -> %s (%0d times) is an edge of modexp_fsm.dot",
                             sname(i), sname(j), seen[i * 32 + j]), legal)
          end
    end
  endtask
`endif

  initial begin
    tb_dump("branch_test");
    do_reset;
    repeat (3) @(negedge clk);      // S_IDLE -> S_IDLE
    check_set("branch");
`ifndef GATE
    $display("---- FSM transitions (RTL only) ----");
    check_transitions;
`endif
    tb_finish("branch_test");
  end
endmodule
