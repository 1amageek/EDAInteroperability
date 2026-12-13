# EDA Interoperability

## Purpose and Scope

Parent: [LSI](../../DESIGN.md). This host package exposes standard interchange mappings, compatibility identity bindings and optional external process execution. Native domain packages remain canonical owners. Numerical/tool qualification belongs to Stage IV and ToolQualification.

Children: [XLS](Sources/XLSInteroperability/DESIGN.md), [OpenDB mapping](Sources/OpenDBInteroperability/DESIGN.md), [compatibility schema](Sources/OpenDBDesignDatabaseSchema/DESIGN.md), [compatibility runtime](Sources/OpenDBDesignDatabaseRuntimeAdapter/DESIGN.md), [DEF mapping](Sources/OpenROADInteroperability/DESIGN.md), [process execution](Sources/OpenROADProcessInteroperability/DESIGN.md), [canonical DEF composition](Sources/OpenROADDesignDatabaseInteroperability/DESIGN.md), [CLI](Sources/EDAInteroperabilityCLI/DESIGN.md).

## Responsibilities and Boundaries

The package owns external spelling, explicit semantic-loss reports and raw execution evidence. An OpenDB-neutral document is not an actual .odb/C++ implementation. The existing compatibility facet persists scoped OID bindings, not canonical domain state. Generic reference-database transactions remain reference-model APIs. Actual physical candidate publication consumes existing domain schema/runtime contracts; it does not promote main or directly modify native storage. XLS dataflow import is a typed value; no new persisted facet is introduced.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [SignoffToolSupport](../../Foundation/SignoffToolSupport/DESIGN.md) | depends on | TimedProcessRunning, concrete control, failure/cleanup ownership | Caller budgets; process groups do not establish container/daemon lifetime |
| [DesignDatabase](../../Foundation/DesignDatabase/DESIGN.md) | depends on | Exact snapshots, immutable plans, submit/status/close | One database, exact base, candidate only |
| [Physical integration](../PhysicalDesignDatabaseIntegration/DESIGN.md) | depends on | Physical state, plan compiler, runtime validator and reader | Same-base gate/PDK/library bindings; no invented geometry/layers/masters |
| [Logic integration](../LogicDesignDatabaseIntegration/DESIGN.md) | depends on | CLI runtime contribution registration | Dataflow is not an existing persisted facet |
| [PDK integration](../PDKDesignDatabaseIntegration/DESIGN.md) | depends on | CLI runtime contribution registration | Content and qualified rules remain lower-owned |
| [Library integration](../StandardCellLibraryDesignDatabaseIntegration/DESIGN.md) | depends on | CLI runtime contribution registration | Actual master authority remains lower-owned |
| [CircuiteFoundation](../../Foundation/CircuiteFoundation/DESIGN.md) | depends on | Artifact identity, digest, loss and provenance values | Content identity is separate from availability |

## Architecture

```text
Typed standard input -> pure mapping -> loss report + exact artifact identity
OpenDB identity bindings -> compatibility plan/runtime -> binding candidate
DEF + exact dependency context -> Physical public plan -> submit -> candidate read
Explicit external request -> owned process -> raw bytes/cleanup + DEF re-import
CLI -> these public operations directly; no universal engine or facade
```

## Contracts and Invariants

Canonical packages never import this package. External implementations cannot be primary or silent fallbacks. Each mapped object and each dropped semantic item is counted independently. Required completeness refuses reported losses. Exact content digests and revisions bind inputs, outputs and mapped objects. Compatibility binding publication and canonical physical publication are distinct results. Unsupported semantics and unknown outcomes remain explicit.

## State, Ownership, and Lifecycle

Mutable parser/transaction state is invocation-owned. There is no conditional raw shared storage or weakened Sendable contract. Callers own configured process runners, concrete cancellation controls and pending cleanup handles. The canonical adapter borrows caller-owned handles/snapshots, closes only snapshots it opens, and retains immutable results. CLI owns its provider/handle lifetimes and records close failure.

## Failure, Concurrency, and Constraints

Time/output/cleanup budgets are explicit runner requirements. Canonical DEF input byte budget is caller-selected. Atomic leaf mkdir refuses EEXIST, including a concurrently created leaf; its parent is caller-authorized and stable throughout the invocation. This is not a whole-root lease. Raw process failure survives filesystem-log failure and retains pending cleanup ownership. Successful subprocess output is not canonical semantic validation or qualification.

## Verification and Change Impact

Mapping tests exercise valid subsets and loss/refusal counters. Process tests distinguish injected observations from real owned POSIX execution and genuine OpenROAD tool execution. API/CLI tests execute exact canonical candidate publication, original-main preservation, capture/reload and typed refusal. Genuine-tool proof remains scoped to the actual binary/host executed; fixture processes never establish real OpenROAD execution. Lower changes require affected consumers, not unchanged corpora, to be rechecked. Package.swift owns exact selected revisions; root task owns cumulative graph/consumer graduation.

Compatibility decision for the DRC failure-ownership readoption: the selected Physical and Physical integration updates preserve their production DEF grammar and public canonical plan/submit/read contracts. The lower DRC runtime now preserves owned process failures across cancellation/deadlines; these unchanged EDA mapping and canonical database paths do not invoke that DRC execution branch. Retained genuine OpenROAD and mapping/process proofs remain valid. Compile/link and the existing canonical API/actual CLI capture-reload consumer bind the new exact dependency closure; they do not constitute DRC execution or qualification evidence.

Compatibility decision for the cleanup dependency append: the selected Physical, Logic integration and Physical integration commits change only their owning design notes and dependency selectors. EDA production/test bytes, DEF grammar and canonical plan/submit/read contracts remain unchanged. The existing public canonical API and actual CLI receipt/capture/refusal/reload consumer verifies the newly linked closure. Previous genuine OpenROAD and mapping/process evidence remains valid within its recorded source/profile scope; it is not repeated or broadened to cleanup/qualification claims.
