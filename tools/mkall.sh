#!/bin/bash
# Writes the projects and the PLLs of the four boards (boards/<board>/)
set -e
cd "$(dirname "$0")/.."
python3 tools/mkboards.py . smc777 smc777_mist_top smc777.sdc "161/250|119/100" "161/320|119/128"
