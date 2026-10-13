# ProcessExecution

## Purpose and Scope

Parent: [OpenROADProcessInteroperability](../DESIGN.md). This implementation component owns the module's owned external process responsibility. No child components.

## Responsibilities and Boundaries

Explicit OpenROAD request, atomic run leaf, raw stdout/stderr and process cleanup. Caller-stable authorized parent; no container/daemon cleanup claim.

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

The caller injects a configured TimedProcessRunning with explicit validated byte/cleanup limits. execute takes concrete TimedProcessControl; arbitrary asynchronous callbacks are not run. Native host leaf mkdir is the single exclusive creation operation, with EEXIST refusal. The authorized parent directory must remain stable. Before/after observations bind executable/input identity; they are not atomic executable leases. Stdout/stderr are persisted as original Data. A lower semantic-loss report is preserved as its typed report at this process boundary. A TimedProcessFailure remains in memory alongside log paths and secondary retention failure; its pending handle must be finished or explicitly transferred.

## State, Ownership, and Lifecycle

Inputs/results are immutable invocation values. Borrowed caller handles/snapshots are not closed by this component. Resources opened here are explicitly closed; pending process cleanup retains its owner rather than an orphan task. There is no target-conditional shared mutable state.

## Failure, Concurrency, and Constraints

Failures retain primary cause and any secondary cleanup/retention failure. A completed process result remains available with its exit code and raw bytes when either log write fails; typed runner configuration/launch refusals retain the lower error. Budgets are explicit caller requirements or unchanged consumed lower contracts. No guessed universal operational default is added.

## Verification and Change Impact

Behavior/refusal tests: [owner](../../../Tests/OpenROADProcessInteroperabilityTests). Mapping/process regressions and actual canonical candidate capture/reload must distinguish mock/compile-only evidence from actual execution.
