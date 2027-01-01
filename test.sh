#!/bin/sh
# Runs all tests and examples of the library: arena and native heap, plain and -O.
# test.sh [CASE...], where a case is such as `native-O`. OBERON names another compiler. Run `gritpack sync` once before.
set -u
cd "$(dirname "$0")" || exit 1
oberon="${OBERON:-oberon}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
bad=0
[ $# -gt 0 ] || set -- arena arena-O native native-O

# The first file is what the second one says, and no record is left behind. judge NAME WANT
judge() {
  if cmp -s "$work/out" "$2" && grep -q 'live_records=0' "$work/err"; then echo "ok  $case $1"
  else echo "FAILED  $case $1"; diff "$work/out" "$2"; cat "$work/err"; bad=1; fi
}
# example NAME [ARGUMENT...]
example() {
  name=$1; shift
  "$oberon" run --member "examples/$name" --heap "$heap" $level --heap-stats . -- "$@" >"$work/out" 2>"$work/err"
  judge "$name" "examples/$name/expected.txt"
}

# A later literal `::peg` runs the reader of grammars in the compiler. So it must build without the actions and without any package.
mkdir -p "$work/alone/src/Peg"
cp src/Peg.ob "$work/alone/src"; cp src/Peg/Reader.ob src/Peg/Frames.ob src/Peg/Nodes.ob "$work/alone/src/Peg"
printf '[package]\nname = "alone"\nversion = "1.0.0"\ndialect = "oberon/07z"\nencoding = "source/utf8"\nfiles = ["src/**"]\n' >"$work/alone/gritpack.toml"
if "$oberon" check --library Peg "$work/alone" >"$work/log" 2>&1 &&
   [ "$(grep -h '^ *IMPORT' src/Peg.ob src/Peg/Reader.ob)" = 'IMPORT Frames := Peg.Frames, Nodes := Peg.Nodes;' ]
then echo "ok  the reader of grammars stands alone"; else echo "FAILED  the reader of grammars needs more"; cat "$work/log"; bad=1; fi

for case; do
  heap=${case%-O}; level=; [ "$case" = "$heap" ] || level=-O
  for member in test examples/calc examples/weather; do
    tests=$member; [ -d "$member/test" ] && tests=$member/test
    : >"$work/log"; status=0
    for module in $(cat $(find "$tests" -name '*.ob') | sed -n 's/^MODULE \(.*Test\);.*/\1/p'); do
      "$oberon" test --member "$member" --filter "$module." --heap "$heap" $level . >>"$work/log" 2>&1 || status=1
    done
    ok=$(grep -c '^ok ' "$work/log"); want=$(cat $(find "$tests" -name '*.ob') | grep -c '^PROCEDURE Test[A-Za-z]*\*')
    echo "== $case, tests of $member: $ok of $want ok"
    [ "$status" = 0 ] && [ "$ok" = "$want" ] || { grep -v '^ok ' "$work/log"; bad=1; }
  done
  example lines; example procedures; example tags; example weather; example calc '2*(3+4)' '10 - 4 - 3' '2 * )' '6/(3-3)'
  "$oberon" run --member tests/memory --heap "$heap" $level --heap-stats . -- left >"$work/out" 2>"$work/err"
  judge 'every way out' tests/memory/left.txt
  "$oberon" run --member tests/every --heap "$heap" $level --heap-stats . >"$work/out" 2>"$work/err"
  judge 'all tests in one program' tests/every/expected.txt
done

# A heap that is too small, and one that fills up. The program is built with the arena, as its messages are.
"$oberon" build --quiet --member tests/memory --heap-size 8M --heap-stats -o "$work/small" . && sh tests/small.sh "$work/small" || bad=1
exit $bad
