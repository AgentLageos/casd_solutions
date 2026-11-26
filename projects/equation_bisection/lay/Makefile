SHELL := /bin/bash
.SHELLFLAGS := -o pipefail -c

TOP := equation_bisection
LAY_DIR := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
SCRIPTS := $(LAY_DIR)scripts
NETLIST := $(LAY_DIR)../syn/results/$(TOP).syn.v

INNOVUS_MODULE ?= innovus
INV_LOAD := { command -v innovus >/dev/null 2>&1 || { { type module >/dev/null 2>&1 || source /etc/profile >/dev/null 2>&1; true; } && module load $(INNOVUS_MODULE); }; }
INV := $(INV_LOAD) && cd $(LAY_DIR) && mkdir -p logs && innovus -overwrite
STEP ?=
export STEP
TTY_IN := < /dev/tty

# place & route steps in flow order, each one restores the database of the previous one
STEPS := init_design floorplan place cts route finish verify

.PHONY: lay lay_gui lay_open $(addprefix lay_,$(STEPS)) clean clean_all

lay: lay_verify

lay_gui:
	$(INV) -files $(SCRIPTS)/gui.tcl -log logs/gui.log $(TTY_IN)

lay_open:
	@test -d $(LAY_DIR)dbs/$(TOP)_final.dat || { echo "Error: no finished layout in $(LAY_DIR)dbs, run make lay first"; exit 1; }
	export STEP=final && $(INV) -files $(SCRIPTS)/gui.tcl -log logs/gui.log $(TTY_IN)

$(NETLIST):
	@echo "Error: $@ does not exist, run make syn in syn/"; exit 1

$(addprefix lay_,$(STEPS)): lay_%: $(LAY_DIR)stamps/%

$(LAY_DIR)stamps/init_design: $(NETLIST)
$(LAY_DIR)stamps/floorplan:   $(LAY_DIR)stamps/init_design
$(LAY_DIR)stamps/place:       $(LAY_DIR)stamps/floorplan
$(LAY_DIR)stamps/cts:         $(LAY_DIR)stamps/place
$(LAY_DIR)stamps/route:       $(LAY_DIR)stamps/cts
$(LAY_DIR)stamps/finish:      $(LAY_DIR)stamps/route
$(LAY_DIR)stamps/verify:      $(LAY_DIR)stamps/finish

$(LAY_DIR)stamps/%:
	$(INV) -nowin -files $(SCRIPTS)/$*.tcl -log logs/$*.log
	@mkdir -p $(@D) && touch $@

clean:
	cd $(LAY_DIR) && rm -rf logs stamps *.log* *.cmd*

clean_all: clean
	cd $(LAY_DIR) && rm -rf dbs reports results timingReports
