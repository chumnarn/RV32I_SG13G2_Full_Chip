SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help
PDK_ROOT ?= $(CURDIR)/IHP-Open-PDK
PDK_COMMIT := c4b8b4e5e7a05f375cca3815d51b3a37721fbf5c
PDK := ihp-sg13g2
PDK_DIR := $(PDK_ROOT)/$(PDK)
PCELL_PATH := $(PDK)/libs.tech/klayout/python
PCELL_API := $(PCELL_PATH)/pycell4klayout-api
PCELL_PREPROCESSOR := $(PCELL_PATH)/pypreprocessor
TOP := chip_top
RUN ?= full
JOBS ?= 4
LIBRELANE ?= librelane
IVERILOG ?= iverilog
VVP ?= vvp
VVP_ARGS ?=
CFG := librelane/config.yaml
FLOW = $(LIBRELANE) --pdk $(PDK) --pdk-root "$(PDK_ROOT)" --manual-pdk -j $(JOBS) $(CFG)
RTL := $(sort $(wildcard src/*.v src/cpu/*.v))
IOMODEL := $(PDK_DIR)/libs.ref/sg13g2_io/verilog/sg13g2_io.v
STDMODELS := $(PDK_DIR)/libs.ref/sg13g2_stdcell/verilog
BONDMODEL := ip/sg13g2_bondpad_70x70_novias/vh/bondpad_70x70_novias.v
NETLIST ?= final/$(RUN)/nl/$(TOP).nl.v
RISCV_PREFIX ?= riscv64-unknown-elf-

.PHONY: help pdk preflight sim gls firmware synth pads pdn sealed full resume openroad klayout
help:
	@printf '%s\n' 'pdk preflight sim firmware synth pads pdn sealed full resume gls openroad klayout' \
		'Options: PDK_ROOT=/absolute/path RUN=full JOBS=4'
pdk:
	@if ! test -f "$(PDK_DIR)/libs.tech/librelane/config.tcl"; then \
		git clone --filter=blob:none --no-checkout https://github.com/IHP-GmbH/IHP-Open-PDK.git "$(PDK_ROOT)"; \
		git -C "$(PDK_ROOT)" sparse-checkout set $(PDK); \
		git -C "$(PDK_ROOT)" checkout --detach $(PDK_COMMIT); \
	fi
	test -f "$(PDK_DIR)/libs.tech/librelane/config.tcl"
	@if test -e "$(PDK_ROOT)/.git"; then \
		git -C "$(PDK_ROOT)" submodule update --init --recursive -- "$(PCELL_API)" "$(PCELL_PREPROCESSOR)"; \
	fi
preflight:
	$(LIBRELANE) --version
	command -v yosys openroad klayout magic netgen
	test -f "$(PDK_DIR)/libs.tech/librelane/config.tcl"
	test -f "$(IOMODEL)"
	@test -f "$(PDK_ROOT)/$(PCELL_API)/source/python/cni/tech.py" && \
	    test -f "$(PDK_ROOT)/$(PCELL_PREPROCESSOR)/pypreprocessor/__init__.py" || \
	    { printf '%s\n' 'KLayout PCell dependencies are missing. Run make pdk with the pinned Git PDK checkout.' >&2; exit 1; }
sim:
	mkdir -p build
	$(IVERILOG) -g2012 -DFUNCTIONAL -s tb_chip -o build/rtl.vvp "$(IOMODEL)" $(RTL) tests/tb_chip.sv
	$(VVP) build/rtl.vvp $(VVP_ARGS) | tee build/rtl-sim.log
gls:
	test -s "$(NETLIST)"
	mkdir -p build
	$(IVERILOG) -g2012 -DFUNCTIONAL -s tb_chip -o build/gls.vvp "$(IOMODEL)" \
		"$(STDMODELS)/sg13g2_stdcell.v" "$(BONDMODEL)" \
		"$(NETLIST)" tests/tb_chip.sv
	$(VVP) build/gls.vvp $(VVP_ARGS) | tee build/gls.log
firmware:
	mkdir -p build
	$(RISCV_PREFIX)as -march=rv32i -mabi=ilp32 -o build/smoke.o firmware/smoke.S
	$(RISCV_PREFIX)ld -m elf32lriscv -Ttext=0 --no-relax -o build/smoke.elf build/smoke.o
	$(RISCV_PREFIX)objcopy -O binary -j .text build/smoke.elf build/smoke.bin
	python3 -c 'from pathlib import Path; import struct; b=Path("build/smoke.bin").read_bytes(); assert 0 < len(b) <= 256; print("".join(f"{w:08x}\n" for (w,) in struct.iter_unpack("<I", b)), end="")' > build/smoke.hex
	diff -u firmware/smoke.hex build/smoke.hex
synth: preflight
	$(FLOW) --run-tag synth-$(RUN) --to Yosys.Synthesis
pads: preflight
	$(FLOW) --run-tag pads-$(RUN) --to OpenROAD.PadRing
pdn: preflight
	$(FLOW) --run-tag pdn-$(RUN) --to OpenROAD.GeneratePDN
sealed: preflight
	$(FLOW) --run-tag sealed-$(RUN) --to KLayout.SealRing --save-views-to final/sealed-$(RUN)
full: preflight
	$(FLOW) --run-tag $(RUN) --save-views-to final/$(RUN)
resume: preflight
	test -n "$(FROM)"
	test -f "librelane/runs/$(RUN)/resolved.json"
	$(FLOW) --run-tag $(RUN) --from "$(FROM)" --save-views-to final/$(RUN)
openroad:
	$(FLOW) --run-tag $(RUN) --flow OpenInOpenROAD
klayout:
	$(FLOW) --run-tag $(RUN) --flow OpenInKLayout
