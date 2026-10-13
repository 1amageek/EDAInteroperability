# DEFMapping

## Purpose and Scope

Parent: [OpenROADInteroperability](../DESIGN.md). This implementation component owns the module's def mapping responsibility. No child components.

## Responsibilities and Boundaries

PhysicalDesignCore parser/writer and per-item semantic-loss report. No native physical algorithm replacement or promotion.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [Module](../DESIGN.md) | parent | Public target contract | Parent indexes this owner rather than duplicating its implementation |

## Architecture

```text
Exact caller input -> validate -> transform/execute -> bind result
Failure -> typed refusal and retained owned evidence
```

## Contracts and Invariants

Each unsupported array element, metadata key and proof item emits a distinct loss path. The unmapped count is per semantic item rather than per nonempty category. The parser/writer remain PhysicalDesignCore-owned. Required completeness refuses loss; optional lossy export never invents required geometry.

## State, Ownership, and Lifecycle

Inputs/results are immutable invocation values. Borrowed caller handles/snapshots are not closed by this component. Resources opened here are explicitly closed; pending process cleanup retains its owner rather than an orphan task. There is no target-conditional shared mutable state.

## Failure, Concurrency, and Constraints

Failures retain primary cause and any secondary cleanup/retention failure. Budgets are explicit caller requirements or unchanged consumed lower contracts. No guessed universal operational default is added.

## Verification and Change Impact

Behavior/refusal tests: [owner](../../../Tests/OpenROADInteroperabilityTests). Mapping/process regressions and actual canonical candidate capture/reload must distinguish mock/compile-only evidence from actual execution.
