#!/bin/zsh
# Integration suite only, under the shared lock, for a worktree whose other gates already passed.
# usage: scripts/gate-it.sh <worktree> <label>
# Logs and the lock live in $GATE_DIR (default: $TMPDIR/poweradmin-gates).
# Braced so zsh parses the whole file first: an edit during a run cannot shift what it reads next.
{
W=$1; L=$2
[ -n "$W" ] && [ -n "$L" ] || { echo "usage: $0 <worktree> <label>"; exit 2; }
F=0
note() { echo "[$L] $1 rc=$2${3:+ $3}"; [ "$2" = 0 ] || F=1; }
G=${GATE_DIR:-${TMPDIR:-/tmp}/poweradmin-gates}; mkdir -p "$G"
cd "$W" || exit 9
composer install -q --no-progress >"$G/$L-install.log" 2>&1 || { echo "[$L] install rc=$?"; exit 1; }
until mkdir "$G/it.lock" 2>/dev/null; do sleep 20; done
vendor/bin/phpunit --testsuite integration >"$G/$L-it.log" 2>&1; rc=$?
rmdir "$G/it.lock"
note "$(git rev-parse --short HEAD) integration" $rc; tail -1 "$G/$L-it.log"
git checkout -- vendor/ && git clean -ffdq vendor/
}; exit $F
