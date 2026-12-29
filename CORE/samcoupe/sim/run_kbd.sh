#!/bin/bash
# Test bench of CORE/vhdl/keyboard.vhd. Needs GHDL.
set -e
cd "$(dirname "$0")"
mkdir -p build && cd build
ghdl -a --std=08 ../../../vhdl/keyboard.vhd ../tb_kbd.vhd
ghdl -e --std=08 tb_kbd
ghdl -r --std=08 tb_kbd
