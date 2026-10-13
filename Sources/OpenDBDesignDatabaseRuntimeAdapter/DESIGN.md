# OpenDBDesignDatabaseRuntimeAdapter

## Purpose and Scope

Parent: [EDAInteroperability](../../DESIGN.md). This SwiftPM target owns compatibility binding runtime. Children are listed below when implementation components exist.

## Responsibilities and Boundaries

Consumes Public database contribution, bounded reads and immutable binding materialization. Candidate contains compatibility identity only.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Exact identity, loss, authority and qualification boundaries | Preserve native canonical ownership |

## Architecture

```text
Caller-owned exact inputs -> Compatibility binding runtime -> typed result or refusal
```

## Contracts and Invariants

Inputs and outputs retain exact content/revision identity. Lossless-required operations refuse unsupported items. No silent backend fallback or successful placeholder is provided. Public interfaces retain Sendable ownership.

## State, Ownership, and Lifecycle

Invocation values own temporary state. Shared-state isolation never branches on target feature flags. Resource owners close resources they acquire and explicitly retain/transfer unfinished cleanup.

## Failure, Concurrency, and Constraints

Applicable budgets and lifecycle constraints are owned by the implementation component or consumed lower contract. Typed failures remain failures, including unknown outcome and cleanup failure.

## Verification and Change Impact

Behavioral test owner: [tests](../../Tests/OpenDBDesignDatabaseIntegrationTests). Tests must exercise actual successful/failed implementation paths. Lower-contract changes invalidate only evidence using changed premises. Compile-only or mock execution is not genuine-tool evidence.
