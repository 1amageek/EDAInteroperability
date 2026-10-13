# EDA Interoperability Design

## Invariants

1. Canonical packages never import `EDAInteroperability`.
2. An external backend cannot be labeled as the canonical primary implementation.
3. No adapter silently invokes another backend after a native failure.
4. Every mapped object is counted and every unmapped semantic item is counted separately.
5. Unsupported semantics are represented by structured losses and lossless-required operations throw.
6. Every artifact or object set is bound to an exact content digest or design revision.

## Adapter boundaries

| Target | Implemented boundary |
|---|---|
| `XLSInteroperability` | LSI combinational RTL subset to DSLX, plus supported textual XLS IR function/proc/channel/state import into canonical `LogicDataflowDesign` |
| `OpenDBInteroperability` | exact DesignDatabase snapshot to/from an OpenDB-neutral object/property/relation document |
| `OpenROADInteroperability` | physical snapshot to/from the supported DEF interchange subset with explicit loss reporting |
| `OpenROADProcessInteroperability` | host-only OpenROAD CLI boundary with immutable run scope, timeout/cancellation, artifact digests, logs, provenance, and DEF re-import validation |

The DSLX exporter validates identifier binding, assignment dependency order, bit width, signedness, operator
operand unification, and conditional result types before declaring semantic completeness. These checks mirror
the XLS DSLX requirement that every expression has a deduced type and operator operands satisfy type constraints.

The XLS IR importer owns syntax tokenization and XLS spelling. `LogicDesign` owns only the external-independent
dataflow/process/channel value graph and its validator. Import normalizes implicit process state reads into
explicit canonical nodes, retains exact source and canonical digests, and fails closed on unsupported operations,
attributes, unresolved SSA values, invalid state transitions, or channel contract mismatches.

Physical DEF export delegates validation and serialization to PhysicalDesignCore.
Its typed serialization failures become `OpenROADInteroperabilityError.invalidSnapshot`,
including missing die and unresolved source-bound geometry. An optional semantic-loss
report cannot permit fabrication of required geometry. Cell fixtures retain explicit
physical dimensions; the bridge does not invent them.

Actual XLS runtime and OpenDB C++ bindings remain outside the pure adapters. OpenROAD process execution is
isolated in the host-only process target and depends on `SignoffToolSupport`; it is never imported by a
canonical package. Tool health, corpus qualification, and trust decisions remain owned by `ToolQualification`.

The OpenDB bridge owns `.odb` conversion, C ABI exposure, OID scope, OID retention, and OpenDB property semantics.
When these mappings are persisted, the bridge registers an interoperability-owned compatibility facet through
ordinary DesignDatabase schema and index contracts. DesignDatabase Core does not name or interpret OpenDB types.

The OpenROAD process target intentionally exposes only a standard-artifact round trip. Stage-specific placement,
CTS, and routing requests must be introduced as typed domain mappings after their semantic and differential
evidence contracts are defined; arbitrary Tcl is not a public API.

## References

- [XLS DSLX reference](https://google.github.io/xls/dslx_reference/)
- [XLS IR semantics](https://google.github.io/xls/ir_semantics/)
- [XLS textual IR parser corpus](https://github.com/google/xls/blob/main/xls/ir/ir_parser_test.cc)
- [OpenROAD application API](https://openroad.readthedocs.io/en/latest/main/src/README.html)
- [OpenROAD command-line interface](https://openroad.readthedocs.io/en/latest/main/README2.html)

## Exact PDK Identity Dependency Adoption

[Package.swift](Package.swift) owns the exact revisions consumed by this package.
This adoption consumes the updated PDKCore product directly or transitively.
[Checked PDK identity values](../PDKKit/Sources/PDKCore/Identity/DESIGN.md)
and their immutable schema-2 representation remain owned by the lower contract.
Manifest discovery/exact loading remains owned by
[PDKDiscovery](../PDKKit/Sources/PDKDiscovery/ManifestLoading/DESIGN.md).
Transitive revisions must agree with the composing Xcircuite graph without overrides.
This dependency change preserves this package's domain implementation; lower
behavioral evidence and host identity/provenance tests establish the consumed
contract, not process qualification or unexecuted domain test coverage.

## Verification and Change Impact

The package manifest consumes the [CoreSpice host deployment contract](../CoreSpice/DESIGN.md#responsibilities-and-boundaries) through its exact dependency closure. Changes to that contract require resolution and affected host-product verification.

## Actual-Cell Host Contract Adoption

This package adopts exact LogicDesign/TimingEngine/PhysicalDesignEngine host
contracts through Package.swift. Foundation encoding of retained logical values
is explicitly supplied by LogicDesignSerialization. Retained draft designs are
not reinterpreted as checked actual-cell netlists or functional proofs. Domain
algorithms and qualification policy remain unchanged; timeout-bounded host tests
verify the consumed execution paths. No local override enters release metadata.
