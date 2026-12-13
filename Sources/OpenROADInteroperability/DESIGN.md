# OpenROADInteroperability

## Purpose and Scope

Parent: [EDAInteroperability](../../DESIGN.md). This SwiftPM target owns def mapping. Children are listed below when implementation components exist.

## Responsibilities and Boundaries

Consumes PhysicalDesignCore parser/writer and per-item semantic-loss report. No native physical algorithm replacement or promotion.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Exact identity, loss, authority and qualification boundaries | Preserve native canonical ownership |
| [PhysicalDesignCore](../../../../Products/PhysicalDesignEngine/Sources/PhysicalDesignCore/DESIGN.md) | depends on | DEF parser/writer and snapshot values | Grammar remains lower-owned; raw input is passed unchanged |
| [Canonical composition](../OpenROADDesignDatabaseInteroperability/DESIGN.md) | used by | Strict DEF mapping | Existing Physical runtime owns domain validation |

## Architecture

```text
Caller-owned exact inputs -> DEF mapping -> typed result or refusal
```

## Contracts and Invariants

Inputs and outputs retain exact content/revision identity. Lossless-required operations refuse unsupported items. No silent backend fallback or successful placeholder is provided. Public interfaces retain Sendable ownership.

## State, Ownership, and Lifecycle

Invocation values own temporary state. Shared-state isolation never branches on target feature flags. Resource owners close resources they acquire and explicitly retain/transfer unfinished cleanup.

## Failure, Concurrency, and Constraints

Applicable budgets and lifecycle constraints are owned by the implementation component or consumed lower contract. Typed failures remain failures, including unknown outcome and cleanup failure.

## Verification and Change Impact

Behavioral test owner: [tests](../../Tests/OpenROADInteroperabilityTests). Tests must exercise actual successful/failed implementation paths. Lower-contract changes invalidate only evidence using changed premises. Compile-only or mock execution is not genuine-tool evidence.

Implementation owner: [DEFMapping](DEFMapping/DESIGN.md).
