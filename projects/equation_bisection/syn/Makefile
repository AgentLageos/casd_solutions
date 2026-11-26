SHELL := /bin/bash
.SHELLFLAGS := -o pipefail -c

TOP := equation_bisection
SYN_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
DC_MODULE ?= syn_dc/2024.09-SP2
DC_LOAD := { type module >/dev/null 2>&1 || source /etc/profile >/dev/null 2>&1; true; } && module load $(DC_MODULE)
DC := $(DC_LOAD) && cd $(SYN_DIR) && DESIGN=$(TOP) dc_shell

.PHONY: syn syn_gui clean clean_all

syn:
	$(DC) -f scripts/syn.tcl 2>&1 | tee syn.log

syn_gui:
	$(DC) -gui -x "set DESIGN $(TOP); source scripts/dc_setup.tcl"

clean:
	cd $(SYN_DIR) && rm -rf WORK *.log *.svf

clean_all: clean
	cd $(SYN_DIR) && rm -rf reports results alib-*
