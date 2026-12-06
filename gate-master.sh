#!/bin/zsh
# Full gate for a master worktree: unit, functional, phpcs, analyse, lint, Phan 8.2, the unit suite
# on PHP 8.2-8.5 (tests:matrix, in the background next to the static checks), then the integration
# suite under the shared lock. SKIP_MATRIX=1 skips the matrix (JS/E2E-only commits), SKIP_IT=1 skips
# integration. The race tests (group concurrency) run only when it-scope.sh says so, or with FULL_IT=1.
# usage: scripts/gate-master.sh <worktree> <label>
# Logs and the lock live in $GATE_DIR (default: $TMPDIR/poweradmin-gates).
# Braced so zsh parses the whole file first: an edit during a run cannot shift what it reads next.
{
W=$1; L=$2
[ -n "$W" ] && [ -n "$L" ] || { echo "usage: $0 <worktree> <label>"; exit 2; }
F=0
note() { echo "[$L] $1 rc=$2${3:+ $3}"; [ "$2" = 0 ] || F=1; }
G=${GATE_DIR:-${TMPDIR:-/tmp}/poweradmin-gates}; mkdir -p "$G"
S=${0:A:h}
cd "$W" || exit 9
echo "[$L] $(git rev-parse --short HEAD) $(pwd)"
composer install -q --no-progress >"$G/$L-install.log" 2>&1 || { echo "[$L] install rc=$?"; exit 1; }
vendor/bin/phpunit --testsuite unit >"$G/$L-unit.log" 2>&1; note unit $?; tail -1 "$G/$L-unit.log"
vendor/bin/phpunit --testsuite functional >"$G/$L-func.log" 2>&1; note functional $?
if [ -z "$SKIP_MATRIX" ]; then
    composer tests:matrix >"$G/$L-matrix.log" 2>&1 &
    MPID=$!
fi
composer check:all >"$G/$L-check.log" 2>&1; note check $?
composer analyse:all >"$G/$L-analyse.log" 2>&1; note analyse $?
composer lint:all >"$G/$L-lint.log" 2>&1; note lint $?
composer compat:8.2 >"$G/$L-compat.log" 2>&1; rc=$?; P=$(grep -cE ' Phan[A-Za-z]+ ' "$G/$L-compat.log"); note compat $rc "phan=$P"; [ "$P" = 0 ] || F=1
if [ -n "$MPID" ]; then
    wait $MPID; note matrix $?
    grep -E '^PHP [0-9.]+: ' "$G/$L-matrix.log" | sort -u | sed "s/^/[$L]   /"
fi
if [ -z "$SKIP_IT" ]; then
    IT_ARGS=(${=$("$S/it-scope.sh" origin/master 2>"$G/$L-it-scope.log")}); echo "[$L] integration scope: $(cat "$G/$L-it-scope.log")"
    until mkdir "$G/it.lock" 2>/dev/null; do sleep 20; done
    vendor/bin/phpunit --testsuite integration "${IT_ARGS[@]}" >"$G/$L-it.log" 2>&1; note integration $?
    rmdir "$G/it.lock"
    tail -1 "$G/$L-it.log"
fi
git checkout -- vendor/ && git clean -ffdq vendor/
}; exit $F
