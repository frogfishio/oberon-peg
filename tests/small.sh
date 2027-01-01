#!/bin/sh
# small.sh PROGRAM: tests/memory, built with a heap of 8 MB and the count of records. Run it in the folder of README.md.
program=$1; bad=0
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT

# 8 MB is too small for the nodes of the long list. The parse must say so, and the program goes on.
if "$program" little 100000 >"$work/out" 2>"$work/err" && grep -q '^1:[0-9]*: no memory$' "$work/out" &&
   grep -q '^and it goes on$' "$work/out" && grep -q 'live_records=0' "$work/err"
then echo 'ok  a small heap'; else echo 'FAILED  a small heap'; cat "$work/out" "$work/err"; bad=1; fi

# The same heap, filled more and more before the parse. There is a tree, or `no memory`, or the program ends where the finished tree is
# copied, as README.md says. All three must occur. With more than that the program cannot even make its text.
trees=0; refused=0; ended=0; held=0
copy=$(grep -n 'TakeBytes(result) + BYTES' src/Peg.ob | sed 's/:.*//' | tr '\n' ' ')
while [ $held -lt 2000 ]; do
  if "$program" filled 16000 $held >"$work/out" 2>"$work/err"; then
    grep -q 'live_records=0' "$work/err" || { echo "FAILED  records are left, $held pieces"; bad=1; }
    case $(cat "$work/out") in 'a tree') trees=$((trees+1)) ;; *': no memory') refused=$((refused+1)) ;; *) cat "$work/out"; bad=1 ;; esac
  else
    line=$(sed -n 's/.*src\/Peg\.ob:\([0-9]*\):.*arena exhausted$/\1/p' "$work/err")
    case " $copy" in *" ${line:-none} "*) ended=$((ended+1)) ;; *) grep -q '/src/Main\.ob:.*arena exhausted$' "$work/err" || { cat "$work/err"; bad=1; } ;; esac
  fi
  held=$((held+8))
done
if [ $trees -gt 0 ] && [ $refused -gt 0 ] && [ $ended -gt 0 ]; then echo "ok  a heap that fills up: $trees trees, $refused refused, $ended ended in the copy"
else echo "FAILED  a heap that fills up: $trees trees, $refused refused, $ended ended in the copy"; bad=1; fi
exit $bad
