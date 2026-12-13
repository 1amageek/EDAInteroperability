# OpenROADProcessInteroperability

## Purpose and Scope

Parent: [EDAInteroperability](../../DESIGN.md). This SwiftPM target owns owned external process. Children are listed below when implementation components exist.

## Responsibilities and Boundaries

Consumes Explicit OpenROAD request, atomic run leaf, raw stdout/stderr and process cleanup. Caller-stable authorized parent; no container/daemon cleanup claim.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Package](../../DESIGN.md) | parent | Exact identity, loss, authority and qualification boundaries | Preserve native canonical ownership |
| [SignoffToolSupport](../../../../Foundation/SignoffToolSupport/DESIGN.md) | depends on | Owned runner/control/failure/cleanup | Caller supplies budgets and finishes pending cleanup |
| [DEF mapping](../OpenROADInteroperability/DESIGN.md) | depends on | Strict reimport | Process success cannot replace semantic validation |
| [CLI](../EDAInteroperabilityCLI/DESIGN.md) | used by | Scoped process command | Launcher runtime identity is separate from wrapper digest |

## Architecture

```text
Caller-owned exact inputs -> Owned external process -> typed result or refusal
```

## Contracts and Invariants

Inputs and outputs retain exact content/revision identity. Lossless-required operations refuse unsupported items. No silent backend fallback or successful placeholder is provided. Public interfaces retain Sendable ownership.

## State, Ownership, and Lifecycle

Invocation values own temporary state. Shared-state isolation never branches on target feature flags. Resource owners close resources they acquire and explicitly retain/transfer unfinished cleanup.

## Failure, Concurrency, and Constraints

Applicable budgets and lifecycle constraints are owned by the implementation component or consumed lower contract. Typed failures remain failures, including unknown outcome and cleanup failure.

## Verification and Change Impact

Behavioral test owner: [tests](../../Tests/OpenROADProcessInteroperabilityTests). Tests must exercise actual successful/failed implementation paths. Lower-contract changes invalidate only evidence using changed premises. Compile-only or mock execution is not genuine-tool evidence.

Implementation owner: [ProcessExecution](ProcessExecution/DESIGN.md).
