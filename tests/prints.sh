#!/bin/sh
# prints.sh PROGRAM FILE [ARGUMENT...]: the program prints what FILE holds, ends with 0, and leaves no record on the heap.
program=$1; want=$2; shift 2
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
"$program" "$@" >"$work/out" 2>"$work/err" || { cat "$work/out" "$work/err"; echo 'it did not end with 0'; exit 1; }
diff "$want" "$work/out" || { echo "it does not print what $want holds"; exit 1; }
grep -q 'live_records=0' "$work/err" || { cat "$work/err"; echo 'records are left'; exit 1; }
