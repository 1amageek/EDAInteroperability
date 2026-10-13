# Mapping

## Purpose and Scope

Parent: [OpenDBInteroperability](../DESIGN.md). This implementation component owns the module's opendb-neutral mapping responsibility. No child components.

## Responsibilities and Boundaries

Exact reference snapshot, object/property/relation mapping and import plan. No .odb/C++ execution or domain runtime publication.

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

Each unmapped field/relation target/spatial entry is independently counted. A generic reference transaction cannot be presented as a canonical domain runtime publication. OIDs remain scoped by exact source content/revision.

## State, Ownership, and Lifecycle

Inputs/results are immutable invocation values. Borrowed caller handles/snapshots are not closed by this component. Resources opened here are explicitly closed; pending process cleanup retains its owner rather than an orphan task. There is no target-conditional shared mutable state.

## Failure, Concurrency, and Constraints

Failures retain primary cause and any secondary cleanup/retention failure. Budgets are explicit caller requirements or unchanged consumed lower contracts. No guessed universal operational default is added.

## Verification and Change Impact

Behavior/refusal tests: [owner](../../../Tests/OpenDBInteroperabilityTests). Mapping/process regressions and actual canonical candidate capture/reload must distinguish mock/compile-only evidence from actual execution.
