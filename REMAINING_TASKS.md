# EDAInteroperability Remaining Tasks

| ID | Priority | Task | Completion evidence |
|---|---|---|---|
| INT-R01 | P0 | Expand the implemented XLS IR importer beyond its function/proc/channel/state and arithmetic/bitwise/comparison/shift core to slice, extend, array, control, side-effect, and block semantics, then qualify it against pinned XLS interpreter/JIT/RTL outputs | retained upstream textual-IR corpus plus differential interpreter/JIT/RTL evidence |
| INT-R02 | P0 | Add a C ABI OpenDB bridge for the neutral document | OpenDB round-trip corpus and OID/loss fixtures |
| INT-R03 | P0 | Qualify the host-only OpenROAD executor against pinned real OpenROAD binaries and a retained LEF/DEF corpus | ToolQualification record plus timeout/cancel/process-tree and semantic differential evidence |
| INT-R04 | P1 | Add retained differential PPA and semantic comparison artifacts | native/external benchmark matrix |
| INT-R05 | P1 | Verify the pure adapters for WASM/Embedded; the host-only OpenROAD process binding is already isolated in its own target | fixed-toolchain compile/link evidence |
