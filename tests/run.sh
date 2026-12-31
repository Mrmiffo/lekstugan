#!/bin/sh
# Runs all parts of the smoke test side by side, and the measuring of freehand letters and digits.
# Set parts="menu soup" to run only some.
# Nothing is heard: the sounds go to a dummy speaker.
# Usage: tests/run.sh <path to the Godot console exe> [screenshot folder]
cd "$(dirname "$0")/.." || exit 1
export godot="$1" shots="$2" out="$(mktemp -d)"
: "${parts:=capitals meadow letters letters-alone letters-bar words words-alone words-capitals words-both words-both-capitals trace-1 trace-2 trace-3 trace-4 trace-5 trace-6 numbers numbers-alone numbers-own numbers-own-alone half-done sums sums-alone sums-small sums-teens sums-tens sums-three sums-times reading reading-alone coloring coloring-tools puzzle-12 puzzle-24 puzzle-40 puzzle-own fire-small fire-middle fire-large police-small police-middle police-large ambulance-small ambulance-middle ambulance-large ambulance-large-end ambulance-leave night-bath night-bed night-all night-leave shop-orders shop-ice shop-vegetables shop-grocery shop-alone shop-leave judge judge_digits judge_people judge_mixed judge_bars bites clumsy-cake clumsy-muffins clumsy-cookies clumsy-pasta clumsy-soup clumsy-pizza cake muffins cookies pasta soup pizza menu settings draw colors gallery}"
# Twelve at a time, so the computer keeps up.
printf '%s\n' $parts | xargs -P 12 -I PART sh -c '
	if [ PART = judge ] || [ PART = judge_digits ] || [ PART = judge_people ] || [ PART = judge_mixed ] || [ PART = judge_bars ]; then
		timeout 90 "$godot" --headless --path . --script tests/PART.gd > "$out/PART" 2>&1
	else
		timeout 60 "$godot" --audio-driver Dummy --path . --resolution 2240x1080 res://tests/smoke_test.tscn -- \
			--part=PART ${shots:+--shots="$shots"} > "$out/PART" 2>&1
	fi
	code=$?
	# A script error ends a part early, without any check failing.
	grep -q "SCRIPT ERROR" "$out/PART" && code=1
	echo "exit $code" >> "$out/PART"'
cat "$out"/*
! grep -q '^exit [1-9]' "$out"/*
