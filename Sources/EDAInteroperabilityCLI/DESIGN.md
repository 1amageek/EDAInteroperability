# EDAInteroperabilityCLI

## Purpose and Scope

Parent: [EDAInteroperability](../../DESIGN.md). This SwiftPM target owns interoperability command entry point. Children are listed below when implementation components exist.

## Responsibilities and Boundaries

Consumes Public mapping/process and domain schema/runtime APIs. Compatibility binding is separate from canonical candidate publication.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Exact identity, loss, authority and qualification boundaries | Preserve native canonical ownership |
| [Canonical composition](../OpenROADDesignDatabaseInteroperability/DESIGN.md) | depends on | Typed candidate publication/read | No reference promotion |
| [Process adapter](../OpenROADProcessInteroperability/DESIGN.md) | depends on | Explicit-budget owned process execution | Genuine tool evidence remains profile-specific |
| [Compatibility runtime](../OpenDBDesignDatabaseRuntimeAdapter/DESIGN.md) | depends on | Identity-binding publication/read | canonicalDesignState=false |

## Architecture

```text
Caller-owned exact inputs -> Interoperability command entry point -> typed result or refusal
```

## Contracts and Invariants

Inputs and outputs retain exact content/revision identity. Lossless-required operations refuse unsupported items. No silent backend fallback or successful placeholder is provided. Public interfaces retain Sendable ownership.

## State, Ownership, and Lifecycle

Invocation values own temporary state. Shared-state isolation never branches on target feature flags. Resource owners close resources they acquire and explicitly retain/transfer unfinished cleanup.

## Failure, Concurrency, and Constraints

Applicable budgets and lifecycle constraints are owned by the implementation component or consumed lower contract. Typed failures remain failures, including unknown outcome and cleanup failure.

## Verification and Change Impact

Behavioral test owner: [tests](../../Tests/OpenROADDesignDatabaseInteroperabilityTests). Tests must exercise actual successful/failed implementation paths. Lower-contract changes invalidate only evidence using changed premises. Compile-only or mock execution is not genuine-tool evidence.

Child: [DatabaseCommands](DatabaseCommands/DESIGN.md). The executable entry is the module composition root.
