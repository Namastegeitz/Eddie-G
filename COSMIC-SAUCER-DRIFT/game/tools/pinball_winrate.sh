#!/usr/bin/env bash
# Galaxy Flip must be won (20,000 points in one game) in at least 97 % of
# games by an imperfect bot: flipper timing with random errors (5 % of balls
# it doesn't flip for, 12 % it flips 0.1-0.25 s late, otherwise up to 0.07 s
# off). Runs GAMES games (default 1000), split over the machine's cores.
#   tools/pinball_winrate.sh [GAMES]
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
GAMES="${1:-1000}"
JOBS="$(nproc 2>/dev/null || echo 2)"
[ "$JOBS" -gt 8 ] && JOBS=8
PER=$(( (GAMES + JOBS - 1) / JOBS ))
tmp="$(mktemp -d)"
for j in $(seq 0 $((JOBS - 1))); do
  from=$(( j * PER + 1 ))
  n=$PER
  [ $(( from + n - 1 )) -gt "$GAMES" ] && n=$(( GAMES - from + 1 ))
  [ "$n" -le 0 ] && continue
  timeout 1800 "$GODOT" --headless --path . res://tests/pinball_winrate.tscn -- --games="$n" --from="$from" > "$tmp/$j.log" 2>&1 &
done
wait
grep -h "^WINRATE" "$tmp"/*.log
total=$(grep -h "^WINRATE" "$tmp"/*.log | awk '{s += $3} END {print s + 0}')
wins=$(grep -h "^WINRATE" "$tmp"/*.log | awk '{s += $5} END {print s + 0}')
rm -rf "$tmp"
if [ "$total" -lt "$GAMES" ]; then
  echo "PINBALL WINRATE FAILED: only $total of $GAMES games ran"
  exit 1
fi
rate=$(awk -v w="$wins" -v t="$total" 'BEGIN {printf "%.2f", 100 * w / t}')
if awk -v w="$wins" -v t="$total" 'BEGIN {exit !(w * 100 >= t * 97)}'; then
  echo "PINBALL WINRATE OK: $wins of $total games won ($rate %, need 97 %)"
else
  echo "PINBALL WINRATE FAILED: $wins of $total games won ($rate %, need 97 %)"
  exit 1
fi
