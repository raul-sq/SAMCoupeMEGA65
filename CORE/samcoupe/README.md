# SAM Coupé para MEGA65

Port del core [SAM-Coupe_MiSTer](https://github.com/MiSTer-devel/SAM-Coupe_MiSTer) de Sorgelig al MEGA65 con el framework MiSTer2MEGA65.

## Estado: hito 1 (arranque)

Hecho y probado en simulación:

- CPU, ASIC, vídeo y sonido SAA1099 del core original.
- 512 KB de RAM en block RAM (`sam_ram.sv`).
- ROM cargada desde `sam_rom.hex`.
- Teclado del MEGA65 convertido a la matriz del SAM (`CORE/vhdl/keyboard.vhd`).
- Reloj de 96 MHz y vídeo PAL de 15 kHz (656x264 a 12 MHz de píxel).

Pendiente:

- Síntesis en Vivado y prueba en hardware (todavía sin hacer).
- Disquetera WD1793 con las unidades virtuales de M2M (hito 2).
- Menú de opciones propio, SID, ratón y RAM externa.

## Ficheros

| Fichero | Origen |
|---|---|
| `sam_core.sv` | Derivado de `SAMCoupe.sv`, sin `hps_io` ni nada de MiSTer |
| `sam_video.sv` | Derivado de `rtl/video.sv`, sin `video_mixer` |
| `sam_ram.sv` | Nuevo; sustituye a `rtl/sdram.sv` |
| `saa1099.sv` | Copia de `rtl/saa1099.sv` con las tablas como `localparam` |
| `T80/` | Copia de `rtl/T80` con dos correcciones de VHDL estándar |
| `sam_rom.hex` | Generado desde `rtl/bios.mif` con `tools/mif2mem.py` |

Las copias existen porque el original usa construcciones que solo acepta Quartus:
instancias VHDL sin `entity`, `wire x[N] = '{...}`, variables locales con inicializador
y señales usadas antes de declararse. El submódulo `CORE/SAM-Coupe_MiSTer` queda sin tocar como referencia.

## Simulación

```
cd CORE/samcoupe/sim
./run.sh 150 149      # 150 fotogramas, vuelca el 149 a build/frame149.ppm
```

Necesita GHDL y Verilator (`sudo apt install ghdl verilator g++ make`). Va a algo menos de un segundo por fotograma.
Para pulsar una tecla: `KEYFRAME=150 KEYROW=6 KEYBIT=0 ./run.sh 260 259` (fila 6, bit 0 = RETURN).

`tb_kbd.vhd` es el banco de pruebas del mapa de teclado para GHDL.

## Mapa de teclado (provisional)

| MEGA65 | SAM Coupé |
|---|---|
| F1, F3, F5, F7, F9, F11, F13 | F1 a F7 |
| Libra, CLR/HOME, asterisco | F8, F9, F0 |
| MEGA | SYMBOL |
| ALT | EDIT |
| CTRL | CNTRL |
| ESC o RUN/STOP | ESC |
| INST/DEL | DELETE |
| Arroba | Comillas |
| Barra | INV |
| RESTORE | NMI |
| HELP | Menú de M2M |
