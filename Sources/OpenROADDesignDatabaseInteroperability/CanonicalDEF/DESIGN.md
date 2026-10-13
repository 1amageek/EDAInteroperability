# CanonicalDEF

## Purpose and Scope

Parent: [OpenROADDesignDatabaseInteroperability](../DESIGN.md). This implementation component owns the module's canonical def composition responsibility. No child components.

## Responsibilities and Boundaries

Existing Physical schema plan/runtime and exact database snapshots. One exact base; dependency roots checked; no promotion or invented geometry.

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

Caller supplies the exact dependency PhysicalDatabaseState context, an authenticated exact-base snapshot, a DEF artifact reference and a byte limit. Digest/length and base/root bindings are verified before producing an immutable existing Physical mutation plan. The lower runtime validates PDK/libraries/masters/layers/geometry. submit publishes only a candidate and preserves rejected/outcomeUnknown statuses. A verification failure after commit retains the already committed receipt and original error; it is never reported as a rejection. Candidate read uses the public Physical reader with caller budget; snapshots opened by this component are closed under the public nonfallible snapshot termination contract. Capture/reload retains exact inputs, plan, receipt and candidate state; it is not promotion or execution qualification.

## State, Ownership, and Lifecycle

Inputs/results are immutable invocation values. Borrowed caller handles/snapshots are not closed by this component. Resources opened here are explicitly closed; pending process cleanup retains its owner rather than an orphan task. There is no target-conditional shared mutable state.

## Failure, Concurrency, and Constraints

Failures retain primary cause and any secondary cleanup/retention failure. Budgets are explicit caller requirements or unchanged consumed lower contracts. No guessed universal operational default is added.

## Verification and Change Impact

Behavior/refusal tests: [owner](../../../Tests/OpenROADDesignDatabaseInteroperabilityTests). Mapping/process regressions and actual canonical candidate capture/reload must distinguish mock/compile-only evidence from actual execution.
