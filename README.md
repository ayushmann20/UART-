# UART in Verilog (8N1, 9600 baud)

A small, readable UART (transmitter + receiver + baud-rate generator) written in Verilog,
simulated with Icarus Verilog and ready to drop into a Vivado project.
The transmitter output is wired internally to the receiver, so the whole design can be
verified as a **loopback**: write a byte in, read the same byte out.

> Built as a Digital System Design (DSD) project at Shri Mata Vaishno Devi University, Katra (B.Tech ECE).

![Loopback waveform](docs/waveform.png)

*One frame (`0xA5`): start bit (0), eight data bits LSB-first (1,0,1,0,0,1,0,1), stop bit (1) -
then `rdy` pulses with `data_out = 0xA5`.*

---

## Features

- 8 data bits, no parity, 1 stop bit (**8N1**), LSB first
- 9600 baud from a 50 MHz clock (TX tick every 5208 clocks)
- Receiver uses **16x oversampling** and samples each bit in the middle
- Simple handshake: `wr_en` / `busy` on TX, `rdy` / `rdy_clr` on RX
- Self-checking testbench (8 byte patterns, PASS/FAIL, watchdog timeout)
- One-command simulation with `make`, waveform viewing with GTKWave

## Architecture

```
                   +--------------------------- uart_top ---------------------------+
                   |                                                                |
                   |   +----------------------+                                     |
   clk  ---------->|-->| baud_rate_generator  |--- tx_enb (1 tick / 5208 clk) --+   |
   rst  ---------->|-->|  (50 MHz -> 9600)    |--- rx_enb (1 tick /  325 clk) -+|   |
                   |   +----------------------+                                ||   |
                   |                                                           ||   |
                   |   +------------+   tx_out / rx_in   +------------+        ||   |
   data_in[7:0] -->|-->|  tx_design |------------------->|  rx_design |--> data_out[7:0]
   wr_en -------->|-->|  (FSM)     |                    |  (FSM)     |--> rdy
   busy <---------|<--|            |                    |            |<-- rdy_clr
                   |   +------------+                    +------------+        |    |
                   +----------------------------------------------------------------+
```

### Modules

| File | Module | Role |
|------|--------|------|
| `src/baud_rate_generator.v` | `baud_rate_generator` | Produces a 1-clock-wide enable at the baud rate (`tx_enb`) and at 16x the baud rate (`rx_enb`) |
| `src/tx_design.v` | `tx_design` | 4-state FSM (idle -> start -> data -> stop) that serialises `data_in` |
| `src/rx_design.v` | `rx_design` | 3-state FSM (start -> data -> stop) with 16x oversampling that rebuilds the byte |
| `src/top_design.v` | `uart_top` | Wires the three blocks together (TX output feeds RX input) |

### Top-level ports (`uart_top`)

| Port | Dir | Width | Description |
|------|-----|-------|-------------|
| `clk` | in | 1 | 50 MHz system clock |
| `rst` | in | 1 | Synchronous reset (active high) |
| `data_in` | in | 8 | Byte to transmit |
| `wr_en` | in | 1 | Pulse high for one clock (while `busy` = 0) to start sending `data_in` |
| `rdy_clr` | in | 1 | Pulse high to clear `rdy` |
| `rdy` | out | 1 | High when a new byte has been received |
| `busy` | out | 1 | High while the transmitter is sending a frame |
| `data_out` | out | 8 | Last received byte (valid while `rdy` is high) |

## Timing

```
clock           = 50 MHz
baud rate       = 9600
TX tick         = 50_000_000 / 9600        = 5208.33  -> counter 0..5207
RX tick (16x)   = 50_000_000 / (9600 * 16) =  325.52  -> counter 0..324
frame           = 1 start + 8 data + 1 stop = 10 bits ~ 1.04 ms
```

Frame on the wire:

```
idle  start  D0 D1 D2 D3 D4 D5 D6 D7  stop  idle
 1      0    <------ LSB first ------>  1      1
```

To use another clock/baud rate, change the two compare values in `baud_rate_generator.v`.

## Getting started

### Requirements
- [Icarus Verilog](https://steveicarus.github.io/iverilog/) (`iverilog`, `vvp`)
- [GTKWave](https://gtkwave.sourceforge.net/) (optional, to view waveforms)
- Python 3 + matplotlib (optional, only for `make plot`)

### Run the simulation

```bash
git clone https://github.com/ayushmann20/uart-verilog.git
cd uart-verilog
make sim      # compile + run the self-checking testbench
make wave     # open build/uart_tb.vcd in GTKWave
make plot     # regenerate docs/waveform.png
make clean
```

Expected output:

```
[PASS] sent 0xa5  received 0xa5
[PASS] sent 0x3c  received 0x3c
[PASS] sent 0x00  received 0x00
[PASS] sent 0xff  received 0xff
[PASS] sent 0x01  received 0x01
[PASS] sent 0x80  received 0x80
[PASS] sent 0x55  received 0x55
[PASS] sent 0xaa  received 0xaa

ALL TESTS PASSED
```

### Using it in Vivado

1. Create a project and add everything in `src/` as design sources (top module: `uart_top`).
2. Add `tb/uart_tb.v` as a simulation source (top: `uart_tb`).
3. Run Behavioral Simulation. Note the full simulation is a few milliseconds of simulated time,
   so set the run length to about 10 ms.

## Repository layout

```
uart-verilog/
├── src/                      # synthesizable RTL
│   ├── baud_rate_generator.v
│   ├── tx_design.v
│   ├── rx_design.v
│   └── top_design.v
├── tb/
│   └── uart_tb.v             # self-checking loopback testbench
├── scripts/
│   └── plot_waveform.py      # VCD -> docs/waveform.png
├── docs/
│   └── waveform.png
├── Makefile
├── LICENSE
└── README.md
```

## Limitations / ideas for extension

- Verified in simulation only (not yet tested on an FPGA board).
- Fixed 8N1 format; no parity or framing-error flag.
- TX and RX are connected internally for loopback; to use it on hardware, bring `tx_out` and
  `rx_in` out as separate pins.
- The stop bit is not sampled, so a framing error is not detected.
- Baud rate is hard-coded; a parameter (`CLK_FREQ`, `BAUD`) would make it reusable.
- Possible additions: parity bit, FIFO buffers, overrun/framing error flags, board demo with a USB-UART.

## Author

**Ayush** ([@ayushmann20](https://github.com/ayushmann20)) - B.Tech ECE, Shri Mata Vaishno Devi University, Katra

## License

Released under the [MIT License](LICENSE).
