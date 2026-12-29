# EDAInteroperability

`EDAInteroperability` contains optional, explicit adapters between LSI canonical models and external EDA
ecosystems. It does not define canonical design state and no canonical package depends on it.

## Responsibility

| EDAInteroperability owns | EDAInteroperability does not own |
|---|---|
| Explicit XLS, OpenDB, and OpenROAD compatibility mappings | Canonical logic, physical, PDK, or database state |
| External identity/loss reporting and oracle/benchmark process adapters | Primary design algorithms or implicit external authority |
| Compatibility-only database metadata for source-scope/OID bindings | Direct canonical revision mutation or release policy |

```mermaid
flowchart BT
  XLS["XLSInteroperability"] --> Logic["LogicIR"]
  OpenDB["OpenDBInteroperability"] --> Database["DesignDatabaseCore"]
  OpenDBSchema["OpenDBDesignDatabaseSchema"] --> Database
  OpenDBRuntime["OpenDBDesignDatabaseRuntimeAdapter"] --> OpenDBSchema
  OpenROAD["OpenROADInteroperability"] --> Physical["PhysicalDesignCore"]
  OpenROADProcess["OpenROADProcessInteroperability\nhost-only"] --> OpenROAD
  OpenROADProcess --> ProcessSupport["SignoffToolSupport"]
  XLS --> Foundation["CircuiteFoundation"]
  OpenDB --> Foundation
  OpenROAD --> Foundation
```

External systems may be selected only for compatibility, oracle comparison, or benchmarking. Native LSI
implementations remain primary. Every conversion returns a structured `InteroperabilityReport`; unsupported
semantics fail closed or remain explicitly represented as losses.

The OpenDB DesignDatabase contribution is compatibility-only. It persists source-scope/OID bindings to
canonical facet, object identity, and exact object-content digest. It does not persist an OpenDB object payload,
replace a canonical domain facet, or grant an external backend authority over a reference.
Its neutral mapping and exact-candidate integration paths are behaviorally tested, and Xcircuite composes the
contribution without exposing it as a canonical mutation capability.

`XLSInteroperability` imports the supported textual XLS IR subset into the external-independent
`LogicDataflowDesign` model. Functions, fixed-width/tuple/array/token values, processes, state initialization,
explicit and implicit state reads, next-state contracts, package-scoped channels, flow control, ordering
strictness, FIFO policy, send/receive, arithmetic, variadic bitwise, reduction, comparison, shift,
concatenation, and bit-reversal operations retain canonical semantics. `XLSOpcodeMapping` is the only layer
that translates XLS opcode spellings into external-independent canonical operation identities. Unknown operations or
attributes produce structured semantic losses and never publish a complete import.

`OpenROADProcessInteroperability` is a separate host-only boundary. It accepts an explicit non-primary
execution plan, reads standard LEF/DEF artifacts, invokes OpenROAD with a generated non-interactive Tcl
driver, and imports the resulting DEF through the pure bridge before publishing success. Canonical physical
state and native physical-design algorithms remain outside this target.

See `DESIGN.md` for ownership and dependency invariants, `REQUIREMENTS.md` for capability gates,
`GOAL_STATUS.md` for the verified state, and `REMAINING_TASKS.md` for remaining integration and qualification work.
