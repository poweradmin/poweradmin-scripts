#!/bin/zsh
# Full gate for a release/3.x worktree on PHP 8.1: composer tests under the shared lock (they reach
# the devcontainer databases on 3.x), phpcs, Phan 8.2 and psalm (3.x ships no phpstan config).
# usage: scripts/gate-3x.sh <worktree> [label]
# Logs and the lock live in $GATE_DIR (default: $TMPDIR/poweradmin-gates).
# Braced so zsh parses the whole file first: an edit during a run cannot shift what it reads next.
{
W=$1; L=${2:-3x}
[ -n "$W" ] || { echo "usage: $0 <worktree> [label]"; exit 2; }
F=0
note() { echo "[$L] $1 rc=$2${3:+ $3}"; [ "$2" = 0 ] || F=1; }
export PATH=/opt/homebrew/opt/php@8.1/bin:$PATH
G=${GATE_DIR:-${TMPDIR:-/tmp}/poweradmin-gates}; mkdir -p "$G"
cd "$W" || exit 9
echo "[$L] $(git rev-parse --short HEAD) $(pwd) PHP $(php -r 'echo PHP_VERSION;')"
composer install -q --no-progress >"$G/$L-install.log" 2>&1 || { echo "[$L] install rc=$?"; exit 1; }
until mkdir "$G/it.lock" 2>/dev/null; do sleep 20; done
composer tests >"$G/$L-tests.log" 2>&1; note tests $?
rmdir "$G/it.lock"
tail -1 "$G/$L-tests.log"
composer check:all >"$G/$L-check.log" 2>&1; note check $?
composer compat:8.2 >"$G/$L-compat.log" 2>&1; rc=$?; P=$(grep -cE ' Phan[A-Za-z]+ ' "$G/$L-compat.log"); note compat $rc "phan=$P"; [ "$P" = 0 ] || F=1
vendor/bin/psalm --no-cache >"$G/$L-psalm.log" 2>&1; note psalm $?
git checkout -- vendor/ && git clean -ffdq vendor/
}; exit $F
