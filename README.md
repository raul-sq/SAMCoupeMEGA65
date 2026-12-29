SAM Coupé for MEGA65
====================

A port of the [MiSTer SAM Coupé core](https://github.com/MiSTer-devel/SAM-Coupe_MiSTer)
to the [MEGA65](https://mega65.org), built with the
[MiSTer2MEGA65](https://github.com/sy2002/MiSTer2MEGA65) framework.

The SAM Coupé is a British Z80 home computer released in 1989 by Miles Gordon
Technology, with 16-colour graphics, a 128-colour palette and six-channel
stereo sound.

**Status: early alpha.** The core boots to SAM BASIC on a real MEGA65 R6.
There is no disk support yet.

Download
--------

Get the `.cor` file from the
[releases page](https://github.com/raul-sq/SAMCoupeMEGA65/releases).
Choose the file for your board:

| Board | Machines | File |
|---|---|---|
| R6 | sold since 2024 | `...-R6.cor` |
| R3, R3A | sold before 2024 | `...-R3.cor` (first shipped with V0.2) |

There are no prebuilt cores for the R4 and R5 development boards, but the Vivado
projects are included. Ask if you need one.

Installation
------------

1. Copy the `.cor` file to the root of your SD card.
2. Hold <kbd>NO SCROLL</kbd> while powering on the MEGA65.
3. Flash the file to a free slot from 1 to 7. Do not use slot 0.
4. Start the core and press <kbd>Space</kbd> on the welcome screen.

What works
----------

- SAM Coupé with 512 KB of RAM, booting to SAM BASIC
- MODE 4 graphics and the 128-colour palette
- SAA1099 sound
- MEGA65 keyboard: each key types the symbol printed on it
- Options menu with HDMI modes, keyboard layout and help pages

Roadmap
-------

- Disk images from the SD card, mounted from the <kbd>HELP</kbd> menu
- Real SAM Coupé disks in the internal floppy drive

Keyboard
--------

By default, each key types the character that the MEGA65 itself types with it.
These are the keys that work differently or have another name on the SAM Coupé:

| MEGA65 | SAM Coupé |
|---|---|
| F1 to F9, SHIFT + F9 (F10) | F1 to F9, F0 |
| MEGA | SYMBOL |
| ALT | EDIT |
| CTRL | CNTRL |
| ESC or RUN/STOP | ESC |
| INST/DEL | DELETE |
| CLR/HOME | INV |
| RESTORE | NMI |
| HELP | Options menu |

Some characters need SHIFT or MEGA:

| Key | SHIFT | MEGA |
|---|---|---|
| `:` | `[` | `{` |
| `;` | `]` | `}` |
| `,` | `<` | `~` |
| `.` | `>` | <code>&#124;</code> |
| `/` | `?` | `\` |

Software that reads the keyboard directly may expect the original key positions. For
that, choose **SAM key positions** in the options menu. In this layout, F1, F3, F5 ...
F13 are F1 to F7, `£`, CLR/HOME and `*` are F8, F9 and F0, `@` is `"` and `/` is INV.

Joysticks
---------

Both ports are connected. Like on the SAM Coupé, they work like number keys:

| | Left | Right | Down | Up | Fire |
|---|---|---|---|---|---|
| Port 1 | 6 | 7 | 8 | 9 | 0 |
| Port 2 | 1 | 2 | 3 | 4 | 5 |

Both can also be read as a Kempston joystick. The joysticks are not tested on real
hardware yet.

Building
--------

You need Vivado and a recursive clone. The zip files from GitHub do not contain the
submodules.

```
git clone --recursive https://github.com/raul-sq/SAMCoupeMEGA65
```

Then open `CORE/CORE-R6.xpr` or `CORE/CORE-R3.xpr` and generate the bitstream. On
Windows, the script that builds the firmware runs in WSL.

Credits
-------

- **Author of the port:** Raúl Santos Quirós ([raul-sq](https://github.com/raul-sq))
- **Contributor:** Claude (Anthropic)
- **SAM Coupé MiSTer core:** Sorgelig
- **MiSTer2MEGA65 framework:** sy2002 and MJoergen
- **SAM Coupé ROM:** Dr Andy Wright

License
-------

GPL v3. See [LICENSE](LICENSE). Some files carry their own compatible
licenses, as stated in their headers.
