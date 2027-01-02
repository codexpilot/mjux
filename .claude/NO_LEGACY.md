# No legacy or backward compatibility

**AIX, JCore and MJUX support only the current contract.** This rule applies to every task, including fixes, refactors, prototypes, generated code and handoffs. Breaking changes are allowed. When a contract changes, replace the superseded behavior in the same task.

## Change the whole contract

1. Identify the current specification and trace the affected producers and consumers across all three repositories. Include stored metadata, SQL, APIs, shared libraries, clients and generators where relevant.
2. Update every affected caller, definition, example, fixture, test and active document together. Remove the superseded implementation and any dependencies used only by it. Leave unrelated work and protected archives untouched.
3. Do not add or retain compatibility shims, deprecated entry points, aliases for retired names, old format readers, dual reads or writes, version switches or feature flags that preserve retired behavior. Never route active code through an archived implementation.
4. Reject retired inputs with a clear error at the boundary. Never silently translate them, infer an old version or retry an obsolete endpoint. Earlier examples and handoffs cannot authorize a compatibility path.

## Stored data

When existing data must change, use a one-time forward migration to the current format. Keep conversion out of the running application. Verify data integrity, migration order and recovery in a disposable environment. Existing approval requirements for destructive operations and deployment still apply.

## Before reporting completion

- Search all three repositories for retired identifiers, formats and callers. Inspect remaining matches and explain any retained migration, historical or rejection-test references.
- Verify the current path end to end. Where old inputs can still reach a boundary, add a regression test that proves rejection. Remove tests that require retired behavior to succeed.
- Run the relevant checks in each affected repository. Report breaking changes, required migration steps, verification results and any blocked consumers. If a consumer cannot be updated, report the blocker and leave the change open. Do not introduce a temporary compatibility layer.
