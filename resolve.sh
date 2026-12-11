#!/bin/bash
set -eu
cd proof
for CASE in "$@"; do
 export CASE
 cp base.lock mix.lock
 if mise exec -- mix deps.get > "$CASE.log" 2>&1; then
   if [ "$CASE" != base ]; then cp mix.lock "$CASE.lock"; fi
   mise exec -- mix hex.audit >> "$CASE.log" 2>&1 || echo "audit exit $?" >> "$CASE.log"
 else
   echo "resolution exit $?" >> "$CASE.log"
 fi
 tail -10 "$CASE.log"
done
