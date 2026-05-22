# 8-bit ALU in VHDL — Design Notes & Justifications

A complete walkthrough of the project: every file, every design decision, and
the reasoning behind it. Use this as a reference when writing the report or
preparing the video demonstration.

---

## 1. Project Goal

Build a combinational **Arithmetic Logic Unit** in VHDL that:

- Takes two 8-bit operands `A`, `B` and a 4-bit `Opcode`.
- Produces an 8-bit `Result`.
- Sets three status flags: `Z` (Zero), `C` (Carry/Borrow), `O` (signed Overflow).
- Supports 8 operations selected by opcodes `0000`–`0111`: ADD, SUB, AND, OR,
  XOR, NOT, INC, DEC.
- Comes with a testbench that proves every operation and every flag works.

This is exactly the specification given in `Project (1).pdf`.

---

## 2. Project Layout

```
arch_proje/
├── alu.vhd          # The ALU design (the DUT — device under test)
├── alu_tb.vhd       # Self-checking testbench
├── Makefile         # Build / simulate / waveform automation
├── README.md        # Quick-start docs
└── DESIGN.md        # This file
```

Only `alu.vhd` and `alu_tb.vhd` are required by the spec. The Makefile and
documentation are convenience extras.

---

## 3. Toolchain Choice — Why GHDL + GTKWave?

**Decision:** Use GHDL (simulator) and GTKWave (waveform viewer).

**Why:**

- **Free and open-source.** No licence, no account, fits the educational use
  case.
- **Native on Linux.** Both available via the system package manager
  (`pacman -S ghdl gtkwave` on Arch, `apt install ghdl gtkwave` on Ubuntu).
- **Lightweight.** Compiles in a fraction of a second; no IDE required.
- **Scriptable.** Plays nicely with a Makefile so the entire flow becomes
  one command — perfect for the video demo.
- **Industry-compatible VHDL.** GHDL implements the IEEE standards (VHDL-87,
  -93, -2002, -2008). We pick `--std=08` (VHDL-2008) for cleaner semantics.

GHDL 4.1.0 is already installed on the development machine.

---

## 4. `alu.vhd` — The ALU Design

### 4.1 Entity

```vhdl
entity alu is
    port (
        A      : in  std_logic_vector(7 downto 0);
        B      : in  std_logic_vector(7 downto 0);
        Opcode : in  std_logic_vector(3 downto 0);
        Result : out std_logic_vector(7 downto 0);
        Z      : out std_logic;
        C      : out std_logic;
        O      : out std_logic
    );
end entity alu;
```

**Justifications:**

- `std_logic_vector` instead of `unsigned`/`signed`: the **ports** stay
  protocol-neutral. The outside world doesn't have to know whether a given
  operand is treated as signed or unsigned — that's an internal decision.
  Inside the architecture we cast to `unsigned` only where needed.
- `std_logic` (resolved 9-value logic) instead of `bit`: it is the de-facto
  industry standard, correctly models tri-state and unknown values, and
  matches the libraries used in synthesis tools.
- Three separate flag pins (`Z`, `C`, `O`) instead of one packed
  `Flags : std_logic_vector(2 downto 0)`: easier to read in waveforms and
  in the testbench; trivially synthesizable; and matches how real CPU status
  registers are usually drawn in diagrams.

### 4.2 Architecture — A Single Combinational Process

```vhdl
architecture behavioral of alu is
begin
    process (A, B, Opcode)
        variable a_ext, b_ext, tmp : unsigned(8 downto 0);
        variable res_v             : std_logic_vector(7 downto 0);
        variable c_v, o_v          : std_logic;
    begin
        ...
        case Opcode is
            ...
        end case;
        Result <= res_v;
        C      <= c_v;
        O      <= o_v;
        if res_v = x"00" then Z <= '1'; else Z <= '0'; end if;
    end process;
end architecture behavioral;
```

**Justifications:**

- **Single process** sensitive to all three inputs makes the design
  unambiguously combinational. Any input change re-triggers the process and
  the outputs settle to their new value within one delta cycle.
- **`case Opcode is …`** — the spec explicitly requests this style. It maps
  cleanly to a multiplexer in synthesis, makes adding new opcodes trivial,
  and is easy to read.
- **Variables instead of intermediate signals.** Variables update
  *immediately* inside the process, so we can read back `tmp` to compute the
  carry and overflow within the same case branch. Using signals would force
  us into extra delta-cycles or split logic across multiple processes.
- **9-bit working values (`unsigned(8 downto 0)`).** Zero-extending `A` and
  `B` to 9 bits gives us a free "carry bit" in position 8 after addition or
  subtraction. This is the textbook way to get the carry/borrow without
  manual half-adder chains:

  ```
  9-bit sum: 1 1111 1111  (e.g. 0xFF + 0x01 = 0x100)
                ^
                bit 8 = unsigned carry-out
  ```

- **Safe defaults at the top of the process** (`c_v := '0'; o_v := '0';
  res_v := (others => '0');`). This guarantees every output is assigned in
  every branch — VHDL would otherwise infer latches if a path didn't assign
  a signal, which would break the "combinational" promise.

### 4.3 Per-Opcode Implementation

| Opcode | Op  | Result formula     | C policy                | O policy (signed)                              |
|:------:|:---:|--------------------|-------------------------|-----------------------------------------------|
| 0000   | ADD | `A + B` low 8 bits | bit 8 of 9-bit sum      | `(A[7]==B[7]) && (R[7]!=A[7])`                |
| 0001   | SUB | `A − B` low 8 bits | bit 8 of 9-bit diff     | `(A[7]!=B[7]) && (R[7]!=A[7])`                |
| 0010   | AND | bitwise AND        | 0                       | 0                                             |
| 0011   | OR  | bitwise OR         | 0                       | 0                                             |
| 0100   | XOR | bitwise XOR        | 0                       | 0                                             |
| 0101   | NOT | `not A` (B unused) | 0                       | 0                                             |
| 0110   | INC | `A + 1`            | 1 iff `A = 0xFF`        | 1 iff `A = 0x7F` (`+127 → −128`)              |
| 0111   | DEC | `A − 1`            | 1 iff `A = 0x00`        | 1 iff `A = 0x80` (`−128 → +127`)              |

**Justifications for the flag formulas:**

- **Carry (unsigned).** For ADD, the carry is simply the 9th bit of the
  extended sum. For SUB, in VHDL's `numeric_std`, `'0' & A − '0' & B` already
  gives the 2's-complement difference; its bit 8 is exactly the borrow flag
  (1 when `A < B` unsigned, 0 otherwise). This matches how every textbook
  defines the borrow.
- **Signed overflow on ADD:** overflow happens only when the two operands
  have the **same** sign but the result's sign **differs**. Adding two
  positives can never give a negative (and vice-versa) unless the magnitude
  exceeded the signed range. Hence
  `(A[7] = B[7]) and (R[7] /= A[7])`.
- **Signed overflow on SUB:** rewrite as `A + (−B)`; overflow then requires
  the operands to have **different** signs (because we flipped B), and the
  result's sign to differ from A's sign. Hence
  `(A[7] /= B[7]) and (R[7] /= A[7])`.
- **INC/DEC overflow:** the only signed boundaries that flip are
  `+127 → −128` and `−128 → +127`. Cheaper to detect by direct compare
  (`A = x"7F"` / `A = x"80"`) than to redo the full add/subtract overflow
  test. The synthesizer reduces both to a small AND of bits anyway.
- **Logical ops (AND/OR/XOR/NOT) leave C and O at 0.** No arithmetic
  happened, so unsigned carry and signed overflow are undefined. Forcing
  them to `0` makes the behavior deterministic and avoids latches.

### 4.4 The Zero Flag

```vhdl
if res_v = x"00" then Z <= '1'; else Z <= '0'; end if;
```

**Justification:** Z is purely a function of the final 8-bit result; it
should be set the same way regardless of how the result was computed. Doing
it once after the case keeps the logic in a single place — DRY and easy to
audit. (It synthesizes to an 8-input NOR gate.)

---

## 5. `alu_tb.vhd` — The Testbench

### 5.1 Why a *Self-Checking* Testbench?

The spec says we must "show that all your instructions are working
correctly." We could just dump values and read them by eye — but that is
slow, error-prone, and hard to demo. A self-checking testbench:

1. **Knows what the expected output should be** for each stimulus.
2. **Compares actual vs expected automatically** and prints PASS/FAIL.
3. **Counts passes and failures** and prints a single summary line.
4. **Asserts no failures** at the end — non-zero exit code if anything broke.

This means the simulator becomes a regression test: if anyone breaks the
ALU later, `make` exits non-zero and the error is obvious.

### 5.2 Structure

```vhdl
entity alu_tb is end entity alu_tb;     -- testbench has no ports

architecture sim of alu_tb is
    signal A_tb, B_tb       : std_logic_vector(7 downto 0) := (others => '0');
    signal Op_tb            : std_logic_vector(3 downto 0) := (others => '0');
    signal R_tb             : std_logic_vector(7 downto 0);
    signal Z_tb, C_tb, O_tb : std_logic;

    function opname(op : std_logic_vector(3 downto 0)) return string is …
begin
    dut : entity work.alu port map ( … );

    stim : process
        procedure run_test ( … ) is …            -- driver + checker
    begin
        run_test(x"0F", x"0A", "0000", x"19", '0', '0', '0');  -- ADD 15+10=25
        ...
        assert fail_cnt = 0 severity failure;
        wait;
    end process;
end architecture;
```

**Justifications:**

- **Empty entity.** A testbench is the top of the simulation; it has no
  ports because nothing is outside it.
- **`entity work.alu` direct instantiation** rather than a component
  declaration: less boilerplate, and impossible to get the port order wrong
  because GHDL checks the entity at elaboration.
- **`run_test` procedure declared inside the process.** Putting the
  procedure inside the process gives it direct access to the testbench
  signals (`A_tb`, `R_tb`, …) and the local pass/fail counters. Calling
  `run_test(a, b, op, expR, expZ, expC, expO)` is far cleaner than
  open-coding `A_tb <= …; wait …; assert …;` for each of the 24 cases.
- **`wait for 10 ns` after driving inputs.** GHDL needs a small simulation
  step to propagate the new inputs through the combinational logic.
  Any positive delay works; 10 ns is short enough to keep the simulation
  fast and long enough to be visually obvious in GTKWave.
- **`opname` helper function** produces readable mnemonics ("ADD", "SUB",
  …) in the log. Three-letter strings padded to width 3 ("OR ", "NOT")
  keeps log columns aligned.

### 5.3 Test Cases & Coverage

24 cases organized to cover the **operation × flag** matrix:

| Operation | Cases | What each case exercises                                       |
|-----------|:-----:|----------------------------------------------------------------|
| ADD       |   5   | normal · unsigned carry · signed overflow · zero · carry+zero  |
| SUB       |   4   | normal/zero (spec example) · borrow · overflow · borrow+OF     |
| AND       |   2   | normal (spec example) · all-zero result                        |
| OR        |   2   | normal · all-zero                                              |
| XOR       |   2   | normal · self-XOR (Z=1)                                        |
| NOT       |   2   | normal · `NOT 0xFF = 0x00` (Z=1)                               |
| INC       |   3   | normal · wrap `0xFF → 0x00` (C=1, Z=1) · OF `0x7F → 0x80`       |
| DEC       |   3   | normal · underflow `0x00 → 0xFF` (C=1) · OF `0x80 → 0x7F`       |

**Justifications:**

- **All three spec examples are present verbatim:** ADD `15+10=25`,
  SUB `10−10=0` (Z=1), AND `10101010 AND 11110000 = 10100000`.
- **Every flag has at least one positive *and* one negative case.** If a
  flag were stuck low or high, at least one test case would catch it.
- **Mixed corner cases:** e.g. `0xFF + 0x01 = 0x00` exercises *both* C and
  Z simultaneously; `0x7F − 0xFF = 0x80` exercises *both* C and O. These
  catch subtle bugs that single-flag tests miss.
- **The "reserved" opcode (`1xxx`)** is intentionally not tested — the spec
  doesn't define behavior; we just default to `0`, which the case
  statement's `when others =>` branch already covers.

---

## 6. `Makefile` — Build & Simulation Glue

Without it the workflow is three commands every iteration:

```bash
ghdl -a alu.vhd alu_tb.vhd     # analyze
ghdl -e alu_tb                  # elaborate
ghdl -r alu_tb                  # run
```

With the Makefile it is just `make`.

**Targets:**

| Command       | What it does                                          |
|---------------|-------------------------------------------------------|
| `make`        | analyze + elaborate + run the testbench               |
| `make wave`   | also dump `alu.vcd`                                   |
| `make view`   | run sim, dump VCD, open GTKWave                       |
| `make clean`  | remove all generated files                            |

**Justifications:**

- **`--std=08` (VHDL-2008).** Cleanest semantics, especially for the
  `numeric_std` operators and `std_logic_textio`.
- **`-fexplicit` flag.** Disambiguates overloaded operators between
  `std_logic_arith` and `numeric_std` styles, which prevents subtle
  toolchain warnings.
- **Variables (`GHDL`, `STD`, `SRC`, `TOP`, `VCD`)** at the top so the
  Makefile is easy to read and tweak (e.g. `make STD=93` to fall back to
  VHDL-93).
- **`?=` for `GHDL` and `STD`.** Allows the environment to override; useful
  if anyone has multiple GHDL versions installed.

---

## 7. End-to-End Flow

The flow under the hood when you type `make`:

1. **Analyze (`ghdl -a`)** — reads `alu.vhd` and `alu_tb.vhd`, parses,
   type-checks, and stores compiled units in `work-obj08.cf`.
2. **Elaborate (`ghdl -e alu_tb`)** — picks the testbench as the top, hooks
   up the `entity work.alu` instantiation, builds a runnable simulation.
3. **Run (`ghdl -r alu_tb`)** — starts at `t = 0`; the stimulus process
   drives inputs, the ALU process re-evaluates the case statement, and
   `writeline(output, l)` prints each PASS/FAIL line. After 24 cases the
   testbench prints the summary and calls `wait`, which halts the
   simulation cleanly.

---

## 8. Verification — What Actually Ran

Running `make` produced:

```
==== ALU testbench starting ====
[ADD]  A=0F B=0A -> R=19  Z=0 C=0 O=0   PASS
[ADD]  A=C8 B=64 -> R=2C  Z=0 C=1 O=0   PASS
[ADD]  A=50 B=50 -> R=A0  Z=0 C=0 O=1   PASS
[ADD]  A=00 B=00 -> R=00  Z=1 C=0 O=0   PASS
[ADD]  A=FF B=01 -> R=00  Z=1 C=1 O=0   PASS
[SUB]  A=0A B=0A -> R=00  Z=1 C=0 O=0   PASS
[SUB]  A=05 B=0A -> R=FB  Z=0 C=1 O=0   PASS
[SUB]  A=80 B=01 -> R=7F  Z=0 C=0 O=1   PASS
[SUB]  A=7F B=FF -> R=80  Z=0 C=1 O=1   PASS
[AND]  A=AA B=F0 -> R=A0  Z=0 C=0 O=0   PASS
[AND]  A=FF B=00 -> R=00  Z=1 C=0 O=0   PASS
[OR ]  A=AA B=0F -> R=AF  Z=0 C=0 O=0   PASS
[OR ]  A=00 B=00 -> R=00  Z=1 C=0 O=0   PASS
[XOR]  A=FF B=0F -> R=F0  Z=0 C=0 O=0   PASS
[XOR]  A=AA B=AA -> R=00  Z=1 C=0 O=0   PASS
[NOT]  A=AA B=00 -> R=55  Z=0 C=0 O=0   PASS
[NOT]  A=FF B=5A -> R=00  Z=1 C=0 O=0   PASS
[INC]  A=0F B=00 -> R=10  Z=0 C=0 O=0   PASS
[INC]  A=FF B=00 -> R=00  Z=1 C=1 O=0   PASS
[INC]  A=7F B=00 -> R=80  Z=0 C=0 O=1   PASS
[DEC]  A=10 B=00 -> R=0F  Z=0 C=0 O=0   PASS
[DEC]  A=00 B=00 -> R=FF  Z=0 C=1 O=0   PASS
[DEC]  A=80 B=00 -> R=7F  Z=0 C=0 O=1   PASS
[DEC]  A=01 B=00 -> R=00  Z=1 C=0 O=0   PASS
==== Summary : 24 passed, 0 failed ====
==== ALU testbench finished ====
```

That confirms:

- All 8 opcodes produce the correct result.
- Zero flag fires only when the result is `0x00`.
- Carry flag correctly tracks unsigned carry/borrow for ADD/SUB/INC/DEC.
- Overflow flag correctly tracks signed arithmetic overflow, including the
  tricky `0x7F − 0xFF = 0x80` case where C *and* O are simultaneously set.

---

## 9. Requirement Coverage Matrix

| Spec requirement                                              | Status |
|---------------------------------------------------------------|:------:|
| 8-bit operand A                                               |   ✓    |
| 8-bit operand B                                               |   ✓    |
| 4-bit opcode                                                  |   ✓    |
| 8-bit result                                                  |   ✓    |
| Zero flag (Z)                                                 |   ✓    |
| Carry/borrow flag (C)                                         |   ✓    |
| Overflow flag (O) — optional                                  |   ✓    |
| Opcode 0000 ADD                                               |   ✓    |
| Opcode 0001 SUB                                               |   ✓    |
| Opcode 0010 AND                                               |   ✓    |
| Opcode 0011 OR                                                |   ✓    |
| Opcode 0100 XOR                                               |   ✓    |
| Opcode 0101 NOT (B ignored)                                   |   ✓    |
| Opcode 0110 INC                                               |   ✓    |
| Opcode 0111 DEC                                               |   ✓    |
| Combinational, case-statement-based design                    |   ✓    |
| Modular & synthesizable                                       |   ✓    |
| `alu.vhd` design file                                         |   ✓    |
| `alu_tb.vhd` testbench file                                   |   ✓    |
| Spec example ADD 15+10=25 covered                             |   ✓    |
| Spec example SUB 10-10=0 (Z=1) covered                        |   ✓    |
| Spec example AND 10101010 & 11110000 = 10100000 covered       |   ✓    |
| All instructions tested with multiple input combinations      |   ✓    |
| Flags verified for correctness                                |   ✓    |

---

## 10. Ideas to Improve (for the Report)

Some directions for the "Any ideas to improve" section of the report:

- **More operations.** Logical shift left/right, arithmetic shift right,
  rotate, compare-only (subtract that discards the result and only sets
  flags). Opcode width is already 4 bits, so we have room for 16 ops.
- **Sign-extended modes.** Add a "signed/unsigned" mode bit so the same
  ADD opcode can drive either flag-update style.
- **Registered output.** Adding an output register (and possibly input
  registers) turns the ALU into a pipelined block, ready for a small CPU
  datapath.
- **Drop the ALU into a real CPU.** Wire it to a tiny program counter and
  register file to build a 1-instruction-per-cycle 8-bit MCU as a
  follow-up project.
- **Formal verification.** Use SymbiYosys or a property-based testbench
  to *prove* the ALU is correct for all 2¹⁶ × 8 input combinations rather
  than just 24 directed tests.
- **Synthesis report.** Push the design through Yosys or Quartus to see
  the gate count, timing, and resource usage on a real FPGA.

---

## 11. Submission Checklist

The spec asks for **three things**:

1. **`alu.vhd` + `alu_tb.vhd`** — done. Zip with:

   ```bash
   zip alu_project.zip alu.vhd alu_tb.vhd
   ```

2. **Report (PDF, ≤ 5 pages)** covering problem · what you learned ·
   improvement ideas. **Title page must include the video link.**

3. **10-minute video demo** — show your face (and your partner's),
   introduce yourselves, walk through the code structure, run the
   testbench, and analyse a few interesting cases (the carry-on-add and
   overflow-on-inc are particularly good ones to walk through).

Both group members must submit. Groups must be exactly two students.
No late submissions accepted.
