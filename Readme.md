# RISC CPU Design Project

**Two-Stage In-Order RISC Processor — Verilog HDL**  
*Computer Architecture Lab · ModelSim Intel FPGA SE 10.5b*

---

## Overview

> The instruction set is a custom 16-bit course design. Despite the repository name, it is not RISC-V.

This project implements a fully functional **16-bit in-order two-stage RISC CPU** in Verilog HDL, simulated using ModelSim Intel FPGA SE 10.5b. The processor features a FETCH/EXECUTE pipeline and supports a complete instruction set including arithmetic, logic, shift, load/store, move, and conditional branch/jump instructions.

A full design report is included as [`compArch.pdf`](./compArch.pdf), covering architecture decisions, implementation details, flag derivations, waveform validation, and program analysis for each task.

---

## Architecture

The CPU uses a **two-stage pipeline**:

```
┌────────────────────────┬──────────────────────────────────────────┐
│         FETCH          │                 EXECUTE                  │
│                        │                                          │
│  Instruction Memory    │   Register File   ALU   Shifter          │
│  Program Counter  ───► │ ──► IR/Decoder ──►  ──►  ──► Write-back │
│  Instruction Reg       │                   PSR                    │
└────────────────────────┴──────────────────────────────────────────┘
```

**Key specs:**
- 16-bit datapath
- 8 general-purpose registers (r0–r7)
- 16-bit address space
- 5-flag Program Status Register: `{F, L, C, N, Z}`
- 16-entry conditional jump/branch table (Jcond / Bcond)
- NOP injection on taken branches to flush the pipeline

---

## Repository Structure

```
.
├── compArch.pdf                # Full design report (start here)
│
│   ├── register_file.v         # 8×16-bit register file
│   └── test_register_file.v    # Testbench — write/read validation
│
│   ├── cla4.v                  # 4-bit Carry Lookahead Adder
│   ├── lcu4.v                  # Lookahead Carry Unit
│   ├── cla16.v                 # 16-bit CLA with C/F overflow flags
│   ├── alu.v                   # ALU (ADD/SUB/CMP/AND/OR/XOR + flags)
│   ├── shifter.v               # 4-stage bidirectional barrel shifter
│   ├── psr.v                   # Program Status Register
│   ├── test_alu.v              # ALU testbench
│   └── test_shifter.v          # Shifter testbench
│
│   ├── pc.v                    # Program Counter (sequential / branch / jump)
│   ├── instruction_reg.v       # Instruction Register with NOP injection
│   ├── decoder.v               # Instruction decoder + condition logic
│   └── test_fetch.v            # Fetch/decode testbench
│
│   ├── top_processor.v         # Top-level CPU integration
│   ├── imem_img                # Instruction memory image (21 instructions)
│   └── test_top_processor.v   # Full CPU testbench
│
└── README.md
```

> **Note:** All reusable modules (e.g. `cla16.v`) are shared across tasks. If your directory structure differs, update the ModelSim `do` scripts or project file paths accordingly.

---

## Tasks

### Task 1 — Register File
8×16-bit register file with:
- Combinational (asynchronous) reads on two independent ports
- Synchronous writes on rising clock edge
- Asynchronous active-high reset

### Task 2 — Execution Unit
- **CLA16**: 16-bit Carry Lookahead Adder with C (unsigned overflow) and F (signed overflow) flags derived purely from the carry chain — no `+` or `-` operators used anywhere in Task 2
- **ALU**: Full `{F, L, C, N, Z}` flag set; Z computed via 16-input NOR
- **Barrel Shifter**: 4-stage cascaded design; 5-bit two's complement shift amount (left = positive, right = negative); handles the `LUI` override and the `-16` edge case
- **PSR**: Selectively latches flags per operation type — ADD/SUB update F and C; CMP updates L, N, Z; others preserve all flags

### Task 3 — Instruction Fetch & Decode
- **PC**: Supports sequential fetch (`PC+1`), displacement-relative branches, and register-indirect jumps; uses a shared CLA adder instance
- **Instruction Register**: Latches instruction fields and injects `NOP (0x0020)` on any taken jump or branch to flush the stale fetch
- **Decoder**: Implements all 16 Jcond/Bcond conditions (EQ, NEQ, LT, SLT, LE, SLE, etc.) against PSR flags

### Task 4 — Full CPU Integration
All modules connected in `top_processor.v`. Write-back uses five tri-state buffers on a shared `RF_DATA_IN` bus. The included instruction memory program implements a **repeating memory-fill loop** that writes `0xFFFF` to data memory addresses `0x0100`–`0x01FE` indefinitely.

---

## ISA Quick Reference

| Format   | Example             | Operation                          |
|----------|---------------------|------------------------------------|
| ALU reg  | `ADD r1, r2`        | r1 = r1 + r2                       |
| ALU imm  | `ADDI r1, #5`       | r1 = r1 + 5                        |
| Shift    | `LSHI r1, #3`       | r1 = r1 << 3                       |
| Load upper | `LUI r1, #0x01`  | r1 = 0x0100                        |
| Move     | `MOV r1, r2`        | r1 = r2                            |
| Load     | `LOAD r1, [r2]`     | r1 = MEM[r2]                       |
| Store    | `STOR r1, [r2]`     | MEM[r2] = r1                       |
| Compare  | `CMP r1, r2`        | Set PSR flags (r1 vs r2)           |
| Branch   | `BEQ #offset`       | if Z=1: PC = PC + offset           |
| Jump     | `JNEQ r3`           | if Z=0: PC = r3                    |
| JAL      | `JAL r3`            | PC = r3; r_link = PC+1             |

Full condition encoding (16 entries) is documented in Table 5 of `compArch.pdf`.

---

## Design Constraints

- No `+` or `-` operators in Task 2 — all arithmetic uses bitwise/CLA logic only
- No `==` operator for zero detection — Z flag uses a 16-input NOR
- No `+` operator in the barrel shifter — right-shift magnitude recovered via carry-chain XOR negation

---

## Author

**Imad Omar**  
Computer Architecture Lab · May 2026
