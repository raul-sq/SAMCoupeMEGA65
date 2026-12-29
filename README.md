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
It is for **MEGA65 R6 boards only**.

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
- MEGA65 keyboard (provisional layout)

Roadmap
-------

- Keyboard layout where each key types the symbol printed on it
- Help pages for the SAM Coupé
- Disk images from the SD card, mounted from the <kbd>HELP</kbd> menu
- Real SAM Coupé disks in the internal floppy drive

Keyboard (provisional)
----------------------

| MEGA65 | SAM Coupé |
|---|---|
| F1, F3, F5, F7, F9, F11, F13 | F1 to F7 |
| £, CLR/HOME, `*` | F8, F9, F0 |
| MEGA | SYMBOL |
| ALT | EDIT |
| CTRL | CNTRL |
| ESC or RUN/STOP | ESC |
| INST/DEL | DELETE |
| `@` | `"` |
| `/` | INV |
| SHIFT + `-` | `/` |
| SHIFT + `+` | `*` |
| RESTORE | NMI |
| HELP | Options menu (still the framework's demo menu) |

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
