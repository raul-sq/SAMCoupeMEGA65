#!/bin/bash
# Simulacion del SAM Coupe con GHDL + Verilator (Linux o WSL).
# Requisitos: sudo apt install ghdl verilator g++ make
# Uso: ./run.sh [fotogramas] [fotogramas a volcar...]   p.ej. ./run.sh 150 149
set -e
cd "$(dirname "$0")"
S=..            # CORE/samcoupe
mkdir -p build && cd build

# 1) La CPU T80 esta en VHDL: se convierte a Verilog con GHDL
if [ ! -f T80pa_synth.v ]; then
   ghdl -a --std=08 -fsynopsys ../$S/T80/T80_Reg.vhd ../$S/T80/T80_MCode.vhd ../$S/T80/T80_ALU.vhd ../$S/T80/T80.vhd ../$S/T80/T80pa.vhd
   ghdl --synth --std=08 -fsynopsys --out=verilog T80pa > T80pa_synth.v
   # retoques para que Verilator acepte la salida de GHDL
   sed -i 's/output \[7:0\] do,/output [7:0] do_o,/; s/assign do = /assign do_o = /; s/\.do(u0_do)/.do_o(u0_do)/; s/u0_\\reg /u0_reg_w/g' T80pa_synth.v
   sed -i '/^  assign alu_q = alu_q;/d' T80pa_synth.v
   awk '/^  wire \[7:0\] alu_q;/{n++; if(n==2) next} {print}' T80pa_synth.v > t.v && mv t.v T80pa_synth.v
fi

# 2) Verilator
cp ../$S/sam_rom.hex .
verilator --cc --exe -O3 --x-assign fast --x-initial fast -Wno-fatal -Wno-WIDTH -Wno-UNOPTFLAT \
   -Wno-PINMISSING -Wno-CASEINCOMPLETE -Wno-CASEX -Wno-MULTIDRIVEN -Wno-COMBDLY --top-module tb \
   ../tb.sv ../$S/sam_core.sv ../$S/sam_video.sv ../$S/sam_ram.sv ../$S/saa1099.sv T80pa_synth.v \
   ../sim_main.cpp -CFLAGS "-O2" -o sim
make -C obj_dir -f Vtb.mk -j"$(nproc)" > make.log

# 3) Ejecutar. Los fotogramas pedidos salen como build/frameN.ppm (800x320, zona util 656x264)
if [ $# -eq 0 ]; then set -- 150 149; fi
./obj_dir/sim "$@"
