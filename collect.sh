#!/bin/bash
# Optional new upstream survey. Run in a separate copy as it refreshes the manifest.
set -euo pipefail
mkdir -p source hex
while read -r package; do
  git clone --depth 1 "https://github.com/mishka-group/$package.git" "source/$package"
  curl -sSL --max-time 25 "https://hex.pm/api/packages/$package" -o "hex/$package.json"
done < packages
python3 releases.py
