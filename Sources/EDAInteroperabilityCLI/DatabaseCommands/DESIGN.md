# Database Commands

## Purpose and Scope

Parent: [CLI](../DESIGN.md). Owns the standalone local SQLite operator profile and thin existing-runtime command composition. No children.

## Responsibilities and Boundaries

The local operator supplies an existing SQLite file and exact database/revision/scope configuration. A scope identifier is not a credential; this local owner policy is not a remote authentication service. Only read/proposeCandidate/inspectOwnOperationOutcome are granted. The CLI never promotes a reference. Existing public registration/handle APIs enforce the consumed domain contracts.

## Related Designs

| Design | Relationship | Contract used | Caution |
|---|---|---|---|
| [CLI](../DESIGN.md) | parent | Direct command entry | No universal facade |
| [Canonical adapter](../../OpenROADDesignDatabaseInteroperability/DESIGN.md) | depends on | prepare/publish/read | Exact caller dependency context |
| [Compatibility runtime](../../OpenDBDesignDatabaseRuntimeAdapter/DESIGN.md) | depends on | Binding plan/submit/read | Identity-binding candidate only |

## Architecture

```text
Local operator profile -> public SQLite container -> registered runtime provider
Exact command -> borrowed handle/snapshot -> public adapter -> capture JSON
Completion/failure -> close owned handle/provider -> explicit result/failure
```

## Contracts and Invariants

Input byte limit and read budgets are supplied by the caller. Successful capture contains exact plan/receipt/state; reload reads the persisted candidate rather than accepting capture JSON as canonical state. Separate classification identifies compatibility binding versus physical canonical candidate. No seed or default geometry is invented.

## State, Ownership, and Lifecycle

Clocks and configuration are immutable. Runtime provider/handle own storage lifecycle. Commands close them on success and failure, preserving primary and secondary cleanup failures. There is no detached task or raw shared mutable state.

## Failure, Concurrency, and Constraints

Any failure after a known commit retains that receipt with the original error, including capture and close failures; it must not be labeled a rejection or unknown commit. Input decoding, authority mismatch, plan rejection, unknown outcome, stale bindings, reader budgets and cleanup failure remain explicit. Caller owns source/artifact availability. Local file authority is not inferred from an opaque identity.

## Verification and Change Impact

The actual executable is invoked against an API-created SQLite database, then independently reopens and verifies captured candidate state. A separate binding-publication command is exercised without calling it domain promotion. Genuine optional tool smoke is separate from controlled process fixtures.

The process-def command consumes the scoped process API with explicit time/byte/cleanup budgets and retries any pending cleanup owner before reporting the original failure. The genuine tool image/ELF identity belongs to the selected launcher runtime evidence, not to a hidden assertion made from the launcher's executable digest.
