# OpenROADDesignDatabaseInteroperability

## Purpose and Scope

Parent: [EDAInteroperability](../../DESIGN.md). This SwiftPM target owns canonical def composition. Children are listed below when implementation components exist.

## Responsibilities and Boundaries

Consumes Existing Physical schema plan/runtime and exact database snapshots. One exact base; dependency roots checked; no promotion or invented geometry.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Exact identity, loss, authority and qualification boundaries | Preserve native canonical ownership |
| [Physical integration](../../../PhysicalDesignDatabaseIntegration/DESIGN.md) | depends on | State, plan compiler, runtime validator and reader | Exact same-base bindings and candidate-only publication |
| [DesignDatabase](../../../../Foundation/DesignDatabase/DESIGN.md) | depends on | Snapshot, submit and close | Borrowed handle ownership remains with caller |
| [CLI](../EDAInteroperabilityCLI/DESIGN.md) | used by | Prepare/publish/read | Capture preserves known receipt after failure |

## Architecture

```text
Caller-owned exact inputs -> Canonical DEF composition -> typed result or refusal
```

## Contracts and Invariants

Inputs and outputs retain exact content/revision identity. Lossless-required operations refuse unsupported items. No silent backend fallback or successful placeholder is provided. Public interfaces retain Sendable ownership.

## State, Ownership, and Lifecycle

Invocation values own temporary state. Shared-state isolation never branches on target feature flags. Resource owners close resources they acquire and explicitly retain/transfer unfinished cleanup.

## Failure, Concurrency, and Constraints

Applicable budgets and lifecycle constraints are owned by the implementation component or consumed lower contract. Typed failures remain failures, including unknown outcome and cleanup failure.

## Verification and Change Impact

Behavioral test owner: [tests](../../Tests/OpenROADDesignDatabaseInteroperabilityTests). Tests must exercise actual successful/failed implementation paths. Lower-contract changes invalidate only evidence using changed premises. Compile-only or mock execution is not genuine-tool evidence.

Implementation owner: [CanonicalDEF](CanonicalDEF/DESIGN.md).
