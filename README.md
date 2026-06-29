# fit-inp-brainfuck-cpu

> A simple 8-bit CPU described in VHDL that works as a hardware BrainF*ck interpreter.

## Overview
This is a **synthesizable 8-bit processor** written in VHDL (`cpu.vhd`) whose instruction set is the esoteric **BrainF*ck** language. A finite-state-machine control unit fetches instructions from program memory, drives an ALU and a data-pointer, and handles I/O, effectively turning BrainF*ck into machine code executed in hardware.

The project was built for the FITkit platform (course **INP – Design of Computer Systems**).

## Files
- `cpu.vhd` — the processor (datapath + FSM control unit)
- `inp.png` — block schematic of the design
- `inp.srp` — a sample BrainF*ck program

## Tech
VHDL (synthesizable RTL), finite-state machine design.

---

*Coursework from FIT VUT / BUT Brno — Faculty of Information Technology. Author: Oliver Golec (`xgolec00`).*
