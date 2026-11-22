// Shared helpers for the self-checking tests in source/tb, `include "tb_utils.svh"
// inside the test module. Works with ncverilog/xcelium and verilator --timing.
//
// The test module provides `clk` and calls tb_finish() at the end. Every test
// prints exactly one of "TEST PASSED" / "TEST FAILED", the regress targets look for it.

`ifndef TB_UTILS_SVH
`define TB_UTILS_SVH

// Every check prints one line, so the log shows what went in, what came out and
// what was expected:
//   ok    1230000: mul a=3 b=5: got 0f (15), expected 0f (15)
//   ERROR 1250000: mul a=7 b=9: got 3e (62), expected 3f (63)
// `name` carries the inputs, build it with $sformatf("mul a=%0d b=%0d", a, b).
// +quiet suppresses the "ok" lines (mismatches are always printed), tests with
// many vectors print only the first tb_ok_max passing lines.

// compare a value against the expected one, count mismatches
`define CHECK_EQ(name, got, exp) \
  begin \
    checks = checks + 1; \
    if ((got) !== (exp)) begin \
      errors = errors + 1; \
      $display("ERROR %0t: %s: got %h (%0d), expected %h (%0d)", $time, name, got, got, exp, exp); \
    end else if (tb_print_ok()) begin \
      $display("ok    %0t: %s: got %h (%0d), expected %h (%0d)", $time, name, got, got, exp, exp); \
    end \
  end

// a condition without a single expected value (e.g. "done within N cycles")
`define CHECK(name, cond) \
  begin \
    checks = checks + 1; \
    if (!(cond)) begin \
      errors = errors + 1; \
      $display("ERROR %0t: %s", $time, name); \
    end else if (tb_print_ok()) begin \
      $display("ok    %0t: %s", $time, name); \
    end \
  end

integer checks = 0;
integer errors = 0;
integer tb_ok_max = 1000;   // a test may lower this, e.g. random_test
integer tb_ok_printed = 0;

function automatic bit tb_print_ok();
  begin
    tb_print_ok = 0;
    if (!$test$plusargs("quiet")) begin
      if (tb_ok_printed < tb_ok_max) tb_print_ok = 1;
      else if (tb_ok_printed == tb_ok_max)
        $display("... further passing checks not printed (tb_ok_max = %0d)", tb_ok_max);
      tb_ok_printed = tb_ok_printed + 1;
    end
  end
endfunction

task automatic tb_finish(input string test_name);
  begin
    $display("%s: %0d checks, %0d errors", test_name, checks, errors);
    if (errors == 0 && checks > 0) begin
      $display("TEST PASSED");
      $finish;
    end else begin
      $display("TEST FAILED");
      $fatal(1, "%s failed", test_name);
    end
  end
endtask

// waves only on request (+trace), verilator also needs TRACE=1 at build time.
// File names for system tasks ($dumpfile, $readmemh, $fopen) must be a reg vector,
// not a string variable: ncverilog 15.20 stops with *E,STRNOT otherwise.
task automatic tb_dump(input string test_name);
  reg [8*256-1:0] fname;
  begin
    if ($test$plusargs("trace")) begin
      $sformat(fname, "genout/waves/%s.vcd", test_name);
      $dumpfile(fname);
      $dumpvars;
    end
  end
endtask

`endif
