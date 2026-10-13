# OpenDBInteroperability

## Purpose and Scope

Parent: [EDAInteroperability](../../DESIGN.md). This SwiftPM target owns opendb-neutral mapping. Children are listed below when implementation components exist.

## Responsibilities and Boundaries

Consumes Exact reference snapshot, object/property/relation mapping and import plan. No .odb/C++ execution or domain runtime publication.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Exact identity, loss, authority and qualification boundaries | Preserve native canonical ownership |
| [DesignDatabaseCore](../../../DesignDatabase/Sources/DesignDatabaseCore/DESIGN.md) | depends on | Reference snapshot and transaction APIs | This mapping is not the canonical runtime publication path |

## Architecture

```text
Caller-owned exact inputs -> OpenDB-neutral mapping -> typed result or refusal
```

## Contracts and Invariants

Inputs and outputs retain exact content/revision identity. Lossless-required operations refuse unsupported items. No silent backend fallback or successful placeholder is provided. Public interfaces retain Sendable ownership.

## State, Ownership, and Lifecycle

Invocation values own temporary state. Shared-state isolation never branches on target feature flags. Resource owners close resources they acquire and explicitly retain/transfer unfinished cleanup.

## Failure, Concurrency, and Constraints

Applicable budgets and lifecycle constraints are owned by the implementation component or consumed lower contract. Typed failures remain failures, including unknown outcome and cleanup failure.

## Verification and Change Impact

Behavioral test owner: [tests](../../Tests/OpenDBInteroperabilityTests). Tests must exercise actual successful/failed implementation paths. Lower-contract changes invalidate only evidence using changed premises. Compile-only or mock execution is not genuine-tool evidence.

Implementation owner: [Mapping](Mapping/DESIGN.md).
