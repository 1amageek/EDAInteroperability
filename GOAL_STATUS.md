# EDAInteroperability Goal Status

| Area | State | Evidence |
|---|---|---|
| Responsibility isolation | Implemented | Adapter targets depend on canonical packages; no canonical package imports this package |
| Backend authority | Implemented | Foundation rejects an external backend with `primary` purpose |
| XLS compatibility | Partial | Combinational `LogicDesignSnapshot` exports deterministic DSLX; supported textual IR functions, procs, state, channels, transport policy, arithmetic, variadic bitwise, reduction, comparison, shift, concatenation, bit reversal, and send/receive import through an explicit opcode map into validated canonical `LogicDataflowDesign`; slice/extend/array/control/block coverage and runtime differential qualification remain |
| OpenDB compatibility | Partial | Neutral object/property/relation round trip and preflighted transaction import are tested; C ABI and `.odb` corpus remain |
| OpenROAD compatibility | Partial | Supported physical snapshot subset round trips through DEF; host-only process execution retains identity, digests, script, logs, output, and provenance; real OpenROAD corpus qualification remains |
| Portability | Partial | Host-only process target is separated from pure adapters; Native macOS tests pass; WASM and Embedded evidence remains |

```mermaid
flowchart LR
  Canonical["LSI canonical models"] --> Adapter["Pure interoperability adapters"]
  Adapter --> External["Optional external runtime"]
  External --> Evidence["Raw artifacts + provenance"]
  Evidence --> Qualification["ToolQualification"]
  Qualification --> Review["Flow gate / human review"]
```

The process executor is raw evidence production, not a trust decision. `ToolQualification` must consume a
qualified real-tool corpus before a flow may treat a particular OpenROAD binary/version as eligible.
