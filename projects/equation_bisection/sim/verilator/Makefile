# local RTL simulation with verilator, the same tests and vectors as the ncverilog
# flow in sim/. This directory has a .lcp_block, it is not copied to the cluster.
TOP := equation_bisection
VER_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
SIM_DIR := $(abspath $(VER_DIR)..)/
TB_DIR := $(SIM_DIR)../source/tb
TESTS := $(sort $(basename $(notdir $(wildcard $(TB_DIR)/*_test.sv))))
RTL := $(shell grep -v -e '^\s*//' -e '^\s*$$' $(SIM_DIR)rtl.f | sed 's|^|$(SIM_DIR)|')

VERILATOR ?= verilator
VFLAGS := --binary --timing -j 0 -Wno-fatal -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL +incdir+$(TB_DIR) \
	$(if $(TRACE),--trace) $(if $(COV),--coverage) $(VARGS)
# the tests open genout/... relative to sim/, so the binaries run there
RUN = cd $(SIM_DIR) && mkdir -p genout/results genout/waves && $(VER_DIR)obj_dir/$*/V$* $(if $(TRACE),+trace)

.PHONY: help lint vectors regress cov $(TESTS) clean

help:
	@echo "tests:   $(TESTS)"
	@echo "targets: lint <test> regress cov clean, TRACE=1 writes waves to sim/genout/waves"

# RTL only, all warnings, has to be clean
lint:
	$(VERILATOR) --lint-only -Wall --top-module $(TOP) $(RTL)

vectors:
	$(MAKE) --no-print-directory -C $(SIM_DIR) vectors

# verilator creates only the last level of --Mdir, obj_dir/ itself must exist
$(TESTS): %: vectors
	mkdir -p $(VER_DIR)obj_dir/$*
	$(VERILATOR) $(VFLAGS) --top-module $* --Mdir $(VER_DIR)obj_dir/$* $(RTL) $(TB_DIR)/$*.sv
	$(RUN)
	$(if $(COV),mkdir -p $(VER_DIR)cov && mv $(SIM_DIR)coverage.dat $(VER_DIR)cov/$*.dat)

regress: vectors
	@fail=""; for t in $(TESTS); do \
	  if $(MAKE) --no-print-directory -C $(VER_DIR) $$t > $(VER_DIR)$$t.log 2>&1 && grep -q "TEST PASSED" $(VER_DIR)$$t.log; \
	  then echo "PASS $$t"; else echo "FAIL $$t  (sim/verilator/$$t.log)"; fail="$$fail $$t"; fi; \
	done; test -z "$$fail"

# line and toggle coverage of all tests, annotated sources in cov/annotated
cov:
	rm -rf $(VER_DIR)cov $(VER_DIR)obj_dir
	-$(MAKE) --no-print-directory -C $(VER_DIR) regress COV=1
	verilator_coverage --annotate $(VER_DIR)cov/annotated $(VER_DIR)cov/*.dat

clean:
	rm -rf $(VER_DIR)obj_dir $(VER_DIR)cov $(VER_DIR)*.log
