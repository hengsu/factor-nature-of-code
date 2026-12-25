#!/bin/sh
# Regenerate viewer/frames-*.js and viewer/variants/ from the
# Factor model.
set -eu
cd "$(dirname "$0")"
FACTOR="${FACTOR:-$HOME/workspace/tools/factor/factor}"
"$FACTOR" -roots="$PWD" -e='USING: nature.export ; "viewer" export-frames "viewer/variants" export-variants'
ls -lh viewer/frames-*.js viewer/variants/
