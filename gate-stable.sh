#!/bin/zsh
# Full gate for a release/4.x worktree: tests, phpcs, analyse, Phan 8.2, then the integration
# suite under a shared lock (integration suites of different branches collide on scratch DBs).
# The race tests (group concurrency, 4.5.x) run only when it-scope.sh says so, or with FULL_IT=1.
# usage: scripts/gate-stable.sh <worktree> <label>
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
composer tests >"$G/$L-tests.log" 2>&1; note tests $?; tail -1 "$G/$L-tests.log"
composer check:all >"$G/$L-check.log" 2>&1; note check $?
composer analyse:all >"$G/$L-analyse.log" 2>&1; note analyse $?
composer compat:8.2 >"$G/$L-compat.log" 2>&1; rc=$?; P=$(grep -cE ' Phan[A-Za-z]+ ' "$G/$L-compat.log"); note compat $rc "phan=$P"; [ "$P" = 0 ] || F=1
V=$(sed -nE "s/.*VERSION = '([0-9]+\.[0-9]+)\..*/\1/p" lib/Version.php)
IT_ARGS=(${=$("$S/it-scope.sh" "origin/release/${V}.x" 2>"$G/$L-it-scope.log")}); echo "[$L] integration scope: $(cat "$G/$L-it-scope.log")"
until mkdir "$G/it.lock" 2>/dev/null; do sleep 20; done
vendor/bin/phpunit --testsuite integration "${IT_ARGS[@]}" >"$G/$L-it.log" 2>&1; note integration $?
rmdir "$G/it.lock"
tail -1 "$G/$L-it.log"
git checkout -- vendor/ && git clean -ffdq vendor/
}; exit $F
