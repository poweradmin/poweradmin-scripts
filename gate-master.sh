#!/bin/zsh
# Full gate for a master worktree: unit, functional, phpcs, analyse, lint, Phan 8.2, then the
# integration suite under the shared lock. Integration is skipped with SKIP_IT=1.
# usage: scripts/gate-master.sh <worktree> <label>
# Logs and the lock live in $GATE_DIR (default: $TMPDIR/poweradmin-gates).
W=$1; L=$2
[ -n "$W" ] && [ -n "$L" ] || { echo "usage: $0 <worktree> <label>"; exit 2; }
G=${GATE_DIR:-${TMPDIR:-/tmp}/poweradmin-gates}; mkdir -p "$G"
cd "$W" || exit 9
echo "[$L] $(git rev-parse --short HEAD) $(pwd)"
composer install -q --no-progress >"$G/$L-install.log" 2>&1 || { echo "[$L] install rc=$?"; exit 1; }
vendor/bin/phpunit --testsuite unit >"$G/$L-unit.log" 2>&1; echo "[$L] unit rc=$?"; tail -1 "$G/$L-unit.log"
vendor/bin/phpunit --testsuite functional >"$G/$L-func.log" 2>&1; echo "[$L] functional rc=$?"
composer check:all >"$G/$L-check.log" 2>&1; echo "[$L] check rc=$?"
composer analyse:all >"$G/$L-analyse.log" 2>&1; echo "[$L] analyse rc=$?"
composer lint:all >"$G/$L-lint.log" 2>&1; echo "[$L] lint rc=$?"
composer compat:8.2 >"$G/$L-compat.log" 2>&1; echo "[$L] compat rc=$? phan=$(grep -cE ' Phan[A-Za-z]+ ' "$G/$L-compat.log")"
if [ -z "$SKIP_IT" ]; then
    until mkdir "$G/it.lock" 2>/dev/null; do sleep 20; done
    vendor/bin/phpunit --testsuite integration >"$G/$L-it.log" 2>&1; echo "[$L] integration rc=$?"
    rmdir "$G/it.lock"
    tail -1 "$G/$L-it.log"
fi
git checkout -- vendor/ && git clean -ffdq vendor/
