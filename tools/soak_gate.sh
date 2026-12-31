#!/bin/sh
# The short clean soak before a merge (B-133): seeds 1 to 3, one game hour
# each, with physics. Fails if any run crashes. Read each run's "world:"
# lines for a count that only climbs. SOAK_HOURS and SEEDS override.
# Usage: tools/soak_gate.sh   (in a cloud container: xvfb-run -a tools/soak_gate.sh)
hours=${SOAK_HOURS:-1}
seeds=${SEEDS:-"1 2 3"}
mkdir -p soaks
fail=0
for s in $seeds; do
	log="soaks/gate_seed$s.log"
	echo "soak gate: seed $s, $hours h -> $log"
	if SOAK_HOURS=$hours love . --soak --seed "$s" > "$log" 2>&1; then
		grep "world:" "$log" | tail -1
	else
		echo "soak gate: seed $s FAILED"; grep -m1 "CRASH\|Error" "$log"; fail=1
	fi
done
[ $fail = 0 ] && echo "soak gate: clean" || echo "soak gate: FAILED"
exit $fail
