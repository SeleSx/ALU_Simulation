# Computer Architecture Project — 8-bit ALU in VHDL

A combinational 8-bit Arithmetic Logic Unit written in VHDL, plus a
self-checking testbench.  Built and simulated with **GHDL** and viewed
with **GTKWave**.

## Files

| File         | Description                                       |
|--------------|---------------------------------------------------|
| `alu.vhd`    | ALU design (entity + behavioral architecture).    |
| `alu_tb.vhd` | Self-checking testbench (24 test cases).          |
| `Makefile`   | One-command build / simulate / waveform workflow. |

## Supported operations

| Opcode | Op  | Description       |
|:------:|:---:|-------------------|
| `0000` | ADD | `A + B`           |
| `0001` | SUB | `A - B`           |
| `0010` | AND | `A and B`         |
| `0011` | OR  | `A or  B`         |
| `0100` | XOR | `A xor B`         |
| `0101` | NOT | `not A` (B unused)|
| `0110` | INC | `A + 1`           |
| `0111` | DEC | `A - 1`           |

Status flags: `Z` (Zero), `C` (Carry/Borrow), `O` (signed Overflow).

## How to run

Requires `ghdl` and (optionally) `gtkwave`:

```bash
# Arch / Manjaro
sudo pacman -S ghdl gtkwave

# Debian / Ubuntu
sudo apt install ghdl gtkwave
```

Then from the project folder:

```bash
make            # compile + run the testbench (prints PASS/FAIL for each case)
make wave       # also dump alu.vcd
make view       # open the waveform in GTKWave
make clean      # remove generated files
```

Manual commands (equivalent):

```bash
ghdl -a alu.vhd alu_tb.vhd
ghdl -e alu_tb
ghdl -r alu_tb --vcd=alu.vcd
gtkwave alu.vcd
```

## Expected output (excerpt)

```
==== ALU testbench starting ====
[ADD]  A=0F B=0A -> R=19  Z=0 C=0 O=0   (expected R=19 Z=0 C=0 O=0)  PASS
[ADD]  A=C8 B=64 -> R=2C  Z=0 C=1 O=0   (expected R=2C Z=0 C=1 O=0)  PASS
...
==== Summary : 24 passed, 0 failed ====
==== ALU testbench finished ====
```
