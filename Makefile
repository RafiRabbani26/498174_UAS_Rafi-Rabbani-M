# =============================================================================
# Makefile -- Project UAS SoC PicoRV32 (iCESugar V1.5)
# Jalankan di Command Prompt setelah setenv-oss.bat:
#   make syn   : sintesis RTL -> netlist (Yosys + plugin slang)
#   make sim   : simulasi dengan iVerilog
#   make pnr   : place and route (nextpnr-ice40)
#   make bit   : membuat bitstream (icepack)
#   make prog  : flash bitstream ke board (icesprog)
#   make all   : syn + pnr + bit
# =============================================================================
export PROJECT_NAME = soc_picorv32
export TOP_LEVEL_PROJECT = top_$(PROJECT_NAME)
export DIR_BUILD = build
export DIR_BUILD_PROJECT = $(DIR_BUILD)_$(PROJECT_NAME)
export DIR_SIM_PROJECT = sim_$(PROJECT_NAME)

export DIR_RTL = ../../rtl
export DIR_TCL = ../../tcl
export DIR_TB = ../../tb
export DIR_CONS = ../../cons
export DIR_PCF = $(DIR_CONS)/pcf
export DIR_BITSTREAM = bitstream

export BOARD = icesugarv15
export PCF_FILENAME = $(TOP_LEVEL_PROJECT)_$(BOARD).pcf
export BITSTREAM_FILENAME = $(TOP_LEVEL_PROJECT).bin

.PHONY: all syn sim pnr bit prog clean cleanall

all: syn pnr bit

syn:
	if not exist $(DIR_BUILD) mkdir $(DIR_BUILD)
	cd $(DIR_BUILD) && if not exist $(DIR_BUILD_PROJECT) mkdir $(DIR_BUILD_PROJECT)
	@echo Synthesized using Yosys
	cd $(DIR_BUILD) && cd $(DIR_BUILD_PROJECT) && yosys -m slang -l yosys_syn.log -p "tcl $(DIR_TCL)/$(TOP_LEVEL_PROJECT).tcl"

sim:
	if not exist $(DIR_BUILD) mkdir $(DIR_BUILD)
	cd $(DIR_BUILD) && if not exist $(DIR_SIM_PROJECT) mkdir $(DIR_SIM_PROJECT)
	@echo Simulation using iVerilog
	cd $(DIR_BUILD) && cd $(DIR_SIM_PROJECT) && yosys -m slang -q -l yosys_sim.log -p "tcl $(DIR_TCL)/$(TOP_LEVEL_PROJECT)_sim.tcl"
	cd $(DIR_BUILD) && cd $(DIR_SIM_PROJECT) && iverilog -g2012 -o $(TOP_LEVEL_PROJECT)_tb.vvp $(DIR_TB)/$(TOP_LEVEL_PROJECT)_tb.v $(TOP_LEVEL_PROJECT)_sim.v
	cd $(DIR_BUILD) && cd $(DIR_SIM_PROJECT) && vvp $(TOP_LEVEL_PROJECT)_tb.vvp

pnr:
	cd $(DIR_BUILD) && cd $(DIR_BUILD_PROJECT) && nextpnr-ice40 --up5k --package sg48 --freq 12 --timing-allow-fail --json $(TOP_LEVEL_PROJECT)_netlist.json --pcf $(DIR_PCF)/$(PCF_FILENAME) --asc $(TOP_LEVEL_PROJECT).asc

bit:
	cd $(DIR_BUILD) && cd $(DIR_BUILD_PROJECT) && if not exist $(DIR_BITSTREAM) mkdir $(DIR_BITSTREAM)
	cd $(DIR_BUILD) && cd $(DIR_BUILD_PROJECT) && icepack $(TOP_LEVEL_PROJECT).asc $(DIR_BITSTREAM)/$(BITSTREAM_FILENAME)

prog:
	icesprog $(DIR_BUILD)/$(DIR_BUILD_PROJECT)/$(DIR_BITSTREAM)/$(BITSTREAM_FILENAME)

clean:
	@echo deleting $(DIR_BUILD_PROJECT) and $(DIR_SIM_PROJECT)
	if exist $(DIR_BUILD)\$(DIR_BUILD_PROJECT) rmdir $(DIR_BUILD)\$(DIR_BUILD_PROJECT) /S /Q
	if exist $(DIR_BUILD)\$(DIR_SIM_PROJECT) rmdir $(DIR_BUILD)\$(DIR_SIM_PROJECT) /S /Q

cleanall:
	@echo deleting all build directories
	if exist $(DIR_BUILD) rmdir $(DIR_BUILD) /S /Q
