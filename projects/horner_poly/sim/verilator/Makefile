# local verilator regression over several generated variants. The per-variant flow is
# the generated sim/verilator/genout/<variant>/Makefile. This directory has a
# .lcp_block, it is not copied to the cluster.
TOP := horner_poly
VER_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
ROOT := $(abspath $(VER_DIR)../..)
GEN := $(ROOT)/gen/generate
# generator options of the variants for `make configs`; every variant is generated
# into its genout/$(TOP)<N>/ dirs, linted and regressed. Afterwards the variants that did
# not exist before are removed and the existing ones are generated again with the defaults.
CONFIGS ?= "--mul-stages 0 --add-stages 0" \
	"--mul-stages 1 --add-stages 1" \
	"--mul-stages 3 --add-stages 4" \
	"--degree 1" \
	"--degree 3 --exp-bits 5 --man-bits 10" \
	"--degree 8 --exp-bits 8 --man-bits 7 --mul-stages 1 --add-stages 2"
# the generator's default degree, for configs without --degree
DEFAULT_DEGREE := 6

.PHONY: help configs

help:
	@echo "targets: configs (CONFIGS=\"<generator options>\" ...)"
	@echo "per variant: make -C genout/$(TOP)<N> lint|<test>|regress|cov"

configs:
	@variant_dirs() { for d in source/rtl source/tb sim sim/verilator syn lay; do echo $(ROOT)/$$d/genout/$(TOP)$$1; done; }; \
	fail=""; degs=""; keep=""; for c in $(CONFIGS); do \
	  d=$$(echo " $$c " | sed -n 's/.* --degree \([0-9]*\) .*/\1/p'); d=$${d:-$(DEFAULT_DEGREE)}; \
	  case " $$degs " in *" $$d "*) ;; *) degs="$$degs $$d"; \
	    if [ -d $(ROOT)/source/rtl/genout/$(TOP)$$d ]; then keep="$$keep $$d"; fi;; esac; \
	  echo "== gen/generate $$c"; \
	  if ! ( $(GEN) $$c > /dev/null \
	         && $(MAKE) --no-print-directory -C $(VER_DIR)genout/$(TOP)$$d lint > /dev/null 2>&1 \
	         && $(MAKE) --no-print-directory -C $(VER_DIR)genout/$(TOP)$$d regress ); then fail="$$fail [$$c]"; fi; \
	done; \
	for d in $$degs; do \
	  case " $$keep " in \
	    *" $$d "*) $(GEN) --degree $$d > /dev/null; $(MAKE) --no-print-directory -C $(ROOT)/sim/genout/$(TOP)$$d vectors > /dev/null; \
	               echo "== $(TOP)$$d generated again with the defaults";; \
	    *) rm -rf $$(variant_dirs $$d); echo "== $(TOP)$$d removed";; \
	  esac; \
	done; \
	if [ -n "$$fail" ]; then echo "FAILED:$$fail"; exit 1; fi
