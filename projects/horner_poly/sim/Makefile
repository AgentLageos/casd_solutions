TOP := horner_poly
SIM_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
TB_DIR := ../source/tb
# every source/tb/*_test.sv is one self-checking test, its module name equals the file name
TESTS := $(sort $(basename $(notdir $(wildcard $(SIM_DIR)$(TB_DIR)/*_test.sv))))
# tests that only use the ports (+define+GATE) and therefore also run on the netlists
GATE_TESTS ?= $(TESTS)

COV_OPT = $(if $(COV),-coverage all -covdut $(TOP) -covtest $@ -covoverwrite)
NCV = cd $(SIM_DIR) && mkdir -p logs genout/results genout/waves && ncverilog +access+crw -linedebug +incdir+$(TB_DIR) +incdir+$(TB_DIR)/genout -l logs/$@.log $(COV_OPT) $(NCV_ARGS)
IMC := cd $(SIM_DIR) && imc -nocopyright
PY := cd $(SIM_DIR) && python3 ../python

.PHONY: help vectors regress regress_gate regress_lay $(TESTS) $(addsuffix _gui,$(TESTS)) \
	$(addsuffix _gate,$(GATE_TESTS)) $(addsuffix _gate_gui,$(GATE_TESTS)) \
	$(addsuffix _lay,$(GATE_TESTS)) $(addsuffix _lay_sdf,$(GATE_TESTS)) $(addsuffix _lay_gui,$(GATE_TESTS)) \
	cov_merge cov_report cov_gui clean clean_all

help:
	@echo "tests:      $(TESTS)"
	@echo "targets:    <test> <test>_gui <test>_gate <test>_lay <test>_lay_sdf, regress regress_gate regress_lay"
	@echo "            vectors cov_report cov_gui clean clean_all, COV=1 collects code coverage"

# test vectors and expected results from the python reference model
vectors:
	$(PY)/gen_vectors.py --out genout/inputs $(ARGS)

$(TESTS): %: vectors
	$(NCV) -f rtl.f $(TB_DIR)/$*.sv

$(addsuffix _gui,$(TESTS)): %_gui: vectors
	$(NCV) -f rtl.f $(TB_DIR)/$*.sv -gui

# synthesized netlist from syn/results, functional with the c35 cell models
$(addsuffix _gate,$(GATE_TESTS)): %_gate: vectors
	$(NCV) -f gate.f $(TB_DIR)/$*.sv +define+GATE

$(addsuffix _gate_gui,$(GATE_TESTS)): %_gate_gui: vectors
	$(NCV) -f gate.f $(TB_DIR)/$*.sv +define+GATE -gui

# post-layout netlist from lay/results, optionally with SDF timing
$(addsuffix _lay,$(GATE_TESTS)): %_lay: vectors
	$(NCV) -f lay.f $(TB_DIR)/$*.sv +define+GATE

$(addsuffix _lay_sdf,$(GATE_TESTS)): %_lay_sdf: vectors
	$(NCV) -f lay.f $(TB_DIR)/$*.sv +define+GATE +define+SDF

$(addsuffix _lay_gui,$(GATE_TESTS)): %_lay_gui: vectors
	$(NCV) -f lay.f $(TB_DIR)/$*.sv +define+GATE +define+SDF -gui

# runs every test (target = test name + suffix) and lists the ones without
# "TEST PASSED" in their log, $(1): tests, $(2): suffix
define run_tests
	@fail=""; for t in $(1); do \
	  rm -f $(SIM_DIR)logs/$${t}$(2).log; \
	  $(MAKE) --no-print-directory -C $(SIM_DIR) $${t}$(2) >/dev/null 2>&1; \
	  if grep -q "TEST PASSED" $(SIM_DIR)logs/$${t}$(2).log 2>/dev/null; then echo "PASS $${t}$(2)"; \
	  else echo "FAIL $${t}$(2)  (logs/$${t}$(2).log)"; fail="$$fail $${t}$(2)"; fi; \
	done; test -z "$$fail"
endef

regress:
	$(call run_tests,$(TESTS),)

regress_gate:
	$(call run_tests,$(GATE_TESTS),_gate)

regress_lay:
	$(call run_tests,$(GATE_TESTS),_lay_sdf)

cov_merge:
	$(IMC) -execcmd "merge cov_work/scope/* -out cov_work/merged -overwrite; exit"

cov_report: cov_merge
	$(IMC) -execcmd "load cov_work/merged; report -summary -type -all -out cov_report.txt $(TOP); exit"
	cat $(SIM_DIR)cov_report.txt

cov_gui: cov_merge
	$(IMC) -load cov_work/merged

clean:
	cd $(SIM_DIR) && rm -rf waves.shm genout/results genout/waves *.vcd

clean_all: clean
	cd $(SIM_DIR) && rm -rf INCA_libs xcelium.d .simvision *.history logs *.log *.trn *.dsn *.key cov_work cov_report.txt
