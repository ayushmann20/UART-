# Simple Icarus Verilog + GTKWave flow
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave

SRC   = $(wildcard src/*.v)
TB    = tb/uart_tb.v
BUILD = build

.PHONY: all sim wave plot clean

all: sim

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/uart_tb.vvp: $(SRC) $(TB) | $(BUILD)
	$(IVERILOG) -Wall -o $@ $(SRC) $(TB)

sim: $(BUILD)/uart_tb.vvp
	$(VVP) $<

wave: sim
	$(GTKWAVE) $(BUILD)/uart_tb.vcd &

plot: sim
	python3 scripts/plot_waveform.py

clean:
	rm -rf $(BUILD)
