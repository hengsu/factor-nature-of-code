#!/bin/sh
# Run all vocab tests. tools.test only runs loaded vocabularies,
# so load them explicitly and count the Unit Test blocks.
set -eu
cd "$(dirname "$0")"
FACTOR="${FACTOR:-$HOME/workspace/tools/factor/factor}"
out="$("$FACTOR" -roots="$PWD" -e='USING: tools.test nature.vec nature.sim nature.random nature.oscillation nature.verlet nature.cellular nature.fractal nature.evolution nature.neural nature.neuroevolution ; "nature.vec" test "nature.sim" test "nature.random" test "nature.oscillation" test "nature.verlet" test "nature.cellular" test "nature.fractal" test "nature.evolution" test "nature.neural" test "nature.neuroevolution" test' 2>&1)"
printf '%s\n' "$out"
count="$(printf '%s\n' "$out" | grep -c 'Unit Test:')"
echo "Unit Test blocks: $count"
if printf '%s\n' "$out" | grep -qiE 'fail|error'; then
    echo "FAILURES FOUND" >&2
    exit 1
fi
