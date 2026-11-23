# local RTL simulation with verilator, the same tests and vectors as the ncverilog
# flow in sim/. This directory has a .lcp_block, it is not copied to the cluster.
TOP := horner_poly
VER_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
SIM_DIR := $(abspath $(VER_DIR)..)/
TB_DIR := $(SIM_DIR)../source/tb
TESTS := $(sort $(basename $(notdir $(wildcard $(TB_DIR)/*_test.sv))))
RTL := $(shell grep -v -e '^\s*//' -e '^\s*$$' $(SIM_DIR)rtl.f | sed 's|^|$(SIM_DIR)|')

VERILATOR ?= verilator
VFLAGS := --binary --timing -j 0 -Wno-fatal -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL +incdir+$(TB_DIR) +incdir+$(TB_DIR)/genout \
	$(if $(TRACE),--trace) $(if $(COV),--coverage) $(VARGS)
# the tests open genout/... relative to sim/, so the binaries run there
RUN = cd $(SIM_DIR) && mkdir -p genout/results genout/waves && $(VER_DIR)obj_dir/$*/V$* $(if $(TRACE),+trace)

GEN := $(abspath $(SIM_DIR)../gen/generate)
# generated configurations for `make configs`: each one is generated into genout/, all
# tests run against it, then the default configuration is generated again
CONFIGS ?= "--mul-stages 0 --add-stages 0" \
	"--mul-stages 1 --add-stages 1" \
	"--mul-stages 3 --add-stages 4" \
	"--degree 1" \
	"--degree 3 --exp-bits 5 --man-bits 10" \
	"--degree 8 --exp-bits 8 --man-bits 7 --mul-stages 1 --add-stages 2"

.PHONY: help lint vectors regress configs cov $(TESTS) clean

help:
	@echo "tests:   $(TESTS)"
	@echo "targets: lint <test> regress configs cov clean, TRACE=1 writes waves to sim/genout/waves"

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

# regress for every configuration in CONFIGS (generator options), then back to the default
configs:
	@fail=""; for c in $(CONFIGS); do \
	  echo "== gen/generate $$c"; \
	  if ! ( $(GEN) $$c > /dev/null && $(MAKE) --no-print-directory -C $(VER_DIR) lint > /dev/null 2>&1 \
	         && $(MAKE) --no-print-directory -C $(VER_DIR) regress ); then fail="$$fail [$$c]"; fi; \
	done; \
	$(GEN) > /dev/null; $(MAKE) --no-print-directory -C $(SIM_DIR) vectors > /dev/null; \
	echo "== default configuration generated again"; \
	if [ -n "$$fail" ]; then echo "FAILED:$$fail"; exit 1; fi

# line and toggle coverage of all tests, annotated sources in cov/annotated
cov:
	rm -rf $(VER_DIR)cov $(VER_DIR)obj_dir
	-$(MAKE) --no-print-directory -C $(VER_DIR) regress COV=1
	verilator_coverage --annotate $(VER_DIR)cov/annotated $(VER_DIR)cov/*.dat

clean:
	rm -rf $(VER_DIR)obj_dir $(VER_DIR)cov $(VER_DIR)*.log
