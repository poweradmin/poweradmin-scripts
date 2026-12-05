#!/bin/zsh
# Prints the extra phpunit args for the integration step of a gate: empty (full suite) when
# FULL_IT=1 or the diff against <base> touches code the race tests cover, else excludes them.
# usage: scripts/it-scope.sh <base-ref>   (run inside the worktree)
B=$1
if ! git grep -q "Group('concurrency')" -- tests/integration; then echo "full (no race test group on this branch)" >&2; exit 0; fi
if [ -n "$FULL_IT" ]; then echo "full (FULL_IT)" >&2; exit 0; fi
mb=$(git merge-base HEAD "$B" 2>/dev/null) || { echo "full (no merge base with $B)" >&2; exit 0; }
hits=$(git diff --name-only "$mb" HEAD -- lib sql tests/integration | grep -E \
  '(ZoneOwnership|Db(User|UserGroup|UserGroupMember|ZoneGroup|Zone)Repository|ApiZoneRepository|PdoTransaction|DeadlockRetry|CanonicalZoneIdAllocator|BackendModeMarker|LastSuperAdmin|UserManagementService|GroupMembershipService|ZoneManagementService|PermissionService|SqlDnsBackendProvider|ApiDnsBackendProvider|PowerdnsApiClient|HttpClient)\.php$|^sql/|Concurrency')
if [ -n "$hits" ]; then
    echo "full (diff touches: $(echo $hits | head -3 | tr '\n' ' '))" >&2
    exit 0
fi
echo "quick (race tests skipped; FULL_IT=1 runs them)" >&2
echo "--exclude-group concurrency"
