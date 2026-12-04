#!/usr/bin/env bash
# Runs the three self-checking testbenches with Icarus Verilog.
# Usage (from the repository root):  bash sim/run_tests.sh
set -e
mkdir -p build
for tb in Snake_Game_tb Key_Sync_tb Drawer_tb; do
  echo "=== $tb"
  iverilog -g2012 -s "$tb" -o "build/$tb" rtl/*.v "sim/$tb.v"
  vvp -n "build/$tb" | grep -E "PASS|FAIL"
done
