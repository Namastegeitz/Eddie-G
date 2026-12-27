#!/usr/bin/env bash
# Handling and driving-assist numbers for four settings side by side (about a
# minute on 4 cores). See tests/handling_bench.gd. Extra args go to the bench.
set -u
cd "$(dirname "$0")/.."
out="$(mktemp -d)"
trap 'rm -rf "${out:?}"' EXIT
for m in classic,off stiff,off stiff,light stiff,full; do
  timeout 170 "${GODOT:-godot}" --headless --path . res://tests/handling_bench.tscn --fixed-fps 60 -- --mode=$m "$@" > "$out/$m.log" 2>&1 &
done
wait
for m in classic,off stiff,off stiff,light stiff,full; do grep -E "SCRIPT ERROR|^STEP|^BENCH|NOT FINISHED" "$out/$m.log"; done
