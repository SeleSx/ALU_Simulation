# --------------------------------------------------------------------------
#  ALU project Makefile (GHDL + GTKWave)
#
#  Targets:
#    make            - compile, elaborate and run the testbench
#    make wave       - run sim and dump a waveform to alu.vcd
#    make view       - open alu.vcd in GTKWave
#    make clean      - remove all generated files
# --------------------------------------------------------------------------

GHDL       ?= ghdl
STD        ?= 08
GHDL_FLAGS  = --std=$(STD) -fexplicit

SRC = alu.vhd alu_tb.vhd
TOP = alu_tb
VCD = alu.vcd

all: run

analyze: $(SRC)
	$(GHDL) -a $(GHDL_FLAGS) $(SRC)

elaborate: analyze
	$(GHDL) -e $(GHDL_FLAGS) $(TOP)

run: elaborate
	$(GHDL) -r $(GHDL_FLAGS) $(TOP)

wave: elaborate
	$(GHDL) -r $(GHDL_FLAGS) $(TOP) --vcd=$(VCD)

view: wave
	gtkwave $(VCD) &

clean:
	$(GHDL) --clean --std=$(STD) >/dev/null 2>&1 || true
	rm -f work-obj*.cf $(VCD) *.o $(TOP)

.PHONY: all analyze elaborate run wave view clean
