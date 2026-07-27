# EDAInteroperability Requirements

## Contract

| ID | Requirement | Status |
|---|---|---|
| INT-001 | Canonical packages must not depend on an external interoperability target. | Implemented |
| INT-002 | Native execution is the only backend eligible for the `primary` purpose. | Implemented |
| INT-003 | Every conversion returns deterministic digests, counts, and structured semantic losses. | Implemented |
| INT-004 | Lossless-required conversion fails before publishing a successful result. | Implemented |
| INT-005 | OpenDB import validates the entire neutral document before starting database mutation. | Implemented |
| INT-006 | OpenROAD interchange uses a standard artifact boundary and never mutates a canonical revision directly. | Implemented for the supported DEF subset |
| INT-007 | XLS interoperability covers stateful XLS IR, proc, channel, and import semantics. | Implemented for state/channel plus arithmetic, bitwise, reduction, comparison, shift, concatenation, and bit-reversal operations; slice/extend/array/control/block coverage and runtime differential qualification remain |
| INT-008 | OpenDB interoperability supports a qualified C ABI and `.odb` corpus without adopting its binary layout internally. | Not implemented |
| INT-009 | OpenROAD process execution has explicit timeout, cancellation, provenance, and qualification. | Partially implemented: execution/evidence are implemented; real-tool corpus qualification remains |
| INT-010 | Pure adapters compile for Native, WASM, and Embedded targets with identical failure semantics. | Host-only process code is isolated; pure-target cross-compilation is not verified |

## Verification

Completion requires behavior tests for supported success paths and semantic-loss failures. External runtime
claims additionally require retained tool identity, version, input/output artifacts, differential evidence, and
qualification through `ToolQualification`. A successful pure conversion is not evidence that an external binary
has executed or is production-qualified.
