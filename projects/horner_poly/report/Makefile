# ==============================================================================
# Automated & User-Friendly Makefile for TU Dresden LaTeX Template
# ==============================================================================

ROOT_DIR := $(CURDIR)
BUILD_DIR := $(ROOT_DIR)/build
SRC_DIR := $(ROOT_DIR)/src
CLS_DIR := $(ROOT_DIR)/cls/tudcd
SUBMODULE_DIR := $(ROOT_DIR)/vendor/tudcd-scr
JOB_NEW := thesis_new_design
JOB_CLASSIC := thesis_classic_design

.PHONY: all build-templates pdf-new pdf-classic fix-encoding clean help

all: build-templates pdf-new pdf-classic

# ------------------------------------------------------------------------------
# AUTOMATED ENCODING FIX (Converts any Latin1/ISO-8859 files in src/ to UTF-8)
# ------------------------------------------------------------------------------
fix-encoding:
	@for file in $$(find $(SRC_DIR) -type f -name "*.tex"); do \
		if file -b --mime-encoding "$$file" | grep -q "iso-8859"; then \
			echo "==> Converting $$file to UTF-8..."; \
			iconv -f latin1 -t utf-8 "$$file" > "$$file.tmp" && mv "$$file.tmp" "$$file"; \
		fi \
	done

# ------------------------------------------------------------------------------
# 1. BUILD TEMPLATES / CLASSES
# ------------------------------------------------------------------------------
build-templates:
	@echo "==> Unpacking class files from submodule..."
	@if [ ! -f "$(SUBMODULE_DIR)/build.lua" ]; then \
		echo "ERROR: Submodule not initialized. Run 'git submodule update --init --recursive' first."; \
		exit 1; \
	fi
	cd $(SUBMODULE_DIR) && l3build unpack
	mkdir -p $(CLS_DIR)
	cp -r $(SUBMODULE_DIR)/build/unpacked/* $(CLS_DIR)/
	@echo "==> Class files successfully generated in $(CLS_DIR)."

# ------------------------------------------------------------------------------
# 2. BUILD PDF: NEW DESIGN
# ------------------------------------------------------------------------------
pdf-new: fix-encoding
	@if [ ! -d "$(CLS_DIR)" ] || [ -z "$$(ls -A $(CLS_DIR) 2>/dev/null)" ]; then \
		echo "==> Templates missing, running build-templates automatically..."; \
		$(MAKE) build-templates; \
	fi
	@echo "==> Building PDF with NEW Corporate Design..."
	@mkdir -p $(BUILD_DIR)
	@cd $(SRC_DIR) && find . -type d -exec mkdir -p $(BUILD_DIR)/{} \;
	cp $(ROOT_DIR)/templates/tudcd/config.tex $(SRC_DIR)/active_layout.tex
	cd $(SRC_DIR) && lualatex -output-directory=$(BUILD_DIR) -jobname=$(JOB_NEW) main.tex
	cd $(BUILD_DIR) && biber --input-directory=$(SRC_DIR) $(JOB_NEW)
	cd $(SRC_DIR) && lualatex -output-directory=$(BUILD_DIR) -jobname=$(JOB_NEW) main.tex
	cd $(SRC_DIR) && lualatex -output-directory=$(BUILD_DIR) -jobname=$(JOB_NEW) main.tex
	@echo "==> SUCCESS: $(BUILD_DIR)/$(JOB_NEW).pdf"

# ------------------------------------------------------------------------------
# 3. BUILD PDF: CLASSIC DESIGN
# ------------------------------------------------------------------------------
pdf-classic: fix-encoding
	@echo "==> Building PDF with CLASSIC Corporate Design..."
	@mkdir -p $(BUILD_DIR)
	@cd $(SRC_DIR) && find . -type d -exec mkdir -p $(BUILD_DIR)/{} \;
	cp $(ROOT_DIR)/templates/tudscr/config.tex $(SRC_DIR)/active_layout.tex
	cd $(SRC_DIR) && lualatex -output-directory=$(BUILD_DIR) -jobname=$(JOB_CLASSIC) main.tex
	cd $(BUILD_DIR) && biber --input-directory=$(SRC_DIR) $(JOB_CLASSIC)
	cd $(SRC_DIR) && lualatex -output-directory=$(BUILD_DIR) -jobname=$(JOB_CLASSIC) main.tex
	cd $(SRC_DIR) && lualatex -output-directory=$(BUILD_DIR) -jobname=$(JOB_CLASSIC) main.tex
	@echo "==> SUCCESS: $(BUILD_DIR)/$(JOB_CLASSIC).pdf"

# ------------------------------------------------------------------------------
# CLEANUP
# ------------------------------------------------------------------------------
clean:
	rm -rf $(BUILD_DIR)
	rm -rf $(CLS_DIR)
	rm -f $(SRC_DIR)/active_layout.tex
	rm -rf $(SUBMODULE_DIR)/build
	@echo "==> Clean complete."
