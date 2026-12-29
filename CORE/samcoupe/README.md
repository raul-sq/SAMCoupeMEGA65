# SAM Coupé for MEGA65: core sources

Port of Sorgelig's [SAM-Coupe_MiSTer](https://github.com/MiSTer-devel/SAM-Coupe_MiSTer) core to the MEGA65 with the MiSTer2MEGA65 framework. See the main README for the user's view.

## Files

| File | Origin |
|---|---|
| `sam_core.sv` | Derived from `SAMCoupe.sv`, without `hps_io` and everything else specific to MiSTer |
| `sam_video.sv` | Derived from `rtl/video.sv`, without `video_mixer` |
| `sam_ram.sv` | New; replaces `rtl/sdram.sv`. 512 KB in block RAM |
| `saa1099.sv` | Derived from `rtl/saa1099.sv`: tables as `localparam`, registered mixer inputs to close timing |
| `T80/` | Copy of `rtl/T80` with two corrections for standard VHDL |
| `sam_rom.hex` | Generated from `rtl/bios.mif` with `tools/mif2mem.py` |

The copies exist because the originals use constructs that only Quartus accepts. The submodule `CORE/SAM-Coupe_MiSTer` stays untouched as a reference.

`CORE/vhdl/keyboard.vhd` converts the MEGA65 keyboard to the SAM matrix.

Clock: 96 MHz. Video: 15 kHz PAL, 656x264 visible pixels at 12 MHz.

## Not done yet

- WD1793 floppy controller with the virtual drives of M2M
- SID, mouse and external RAM

## Simulation

Needs GHDL and Verilator: `sudo apt install ghdl verilator g++ make`

```
cd CORE/samcoupe/sim
./run.sh 150 149      # 150 frames, writes frame 149 to build/frame149.ppm
./run_kbd.sh          # test bench of keyboard.vhd
```

To press a SAM key in the first one: `KEYFRAME=150 KEYROW=6 KEYBIT=0 ./run.sh 260 259` (row 6, bit 0 = RETURN).
