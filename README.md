# Sony SMC-777 for MiST, SiDi, SiDi128 and Poseidon

[Versión en español](README_es.md)

The Sony SMC-777, a Japanese home computer of 1983 with 64 KB of RAM, a 3.5" floppy drive, 640x200 and
320x200 graphics, the color palette board of the SMC-777C, the kanji ROM and the SN76489 sound chip, for the
boards of the MiST family.

It is the Calypso core by Manuel Teira ([teiram/calypso-ports](https://github.com/teiram/calypso-ports/tree/master/smc777), version 0.1), from the
[MiSTer core](https://github.com/MiSTer-devel/SonySMC777_MiSTer) by JasonA-dev and Alan Steremberg.

| | Poseidon | SiDi128 | MiST | SiDi |
|---|---|---|---|---|
| FPGA | EP4CGX150 | 10CL120 | EP3C25 | EP4CE22 |
| Video | VGA 6 bits | VGA 8 bits | VGA 6 bits | VGA 6 bits |
| Audio | I2S | I2S | sigma-delta | sigma-delta |
| HDMI | – | yes, with sound | – | – |

The picture for the monitor is 640x480 at 60 Hz (31 kHz). With the scandoubler disabled in the
firmware settings it is the 15 kHz one, for a television.

## HDMI (SiDi128)

The SiDi128 build also drives the HDMI connector (ITE IT6613 transmitter), with the sound:
640x480 at 60 Hz, also when the VGA output is at 15 kHz.

- The ARM of the board configures the transmitter over I2C 1 to 2 s after loading the core. The
  core waits in reset 2.5 s at power-on (not after the OSD reset), so that its first screen
  shows up on the TV.
- The raster of the monitor and the one of the HDMI go on in black when the computer gives no
  picture (in a reset, or before a program sets the video up), so the TV does not lose sync.

## Status

Compiles and meets timing on the four boards (MiST with Quartus 13.1, the others with 17.0):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Logic elements | 10,268 (42 %) | 10,130 (45 %) | 11,125 (9 %) | 10,164 (7 %) |
| M9K memory blocks | 52 of 66 | 52 of 66 | 59 of 432 | 52 of 720 |
| Worst setup / hold | 12.88 / 0.14 ns | 11.50 / 0.13 ns | 12.26 / 0.12 ns | 12.83 / 0.11 ns |

In simulation the computer starts, asks the drive for a disk, reads its first sectors and runs them, and the picture
for the monitor and for the HDMI has the right timing. No disk with programs has been tried here. Not tested on the
boards yet: reports are welcome.

## How to run

Copy `SMC777.ROM` (in `releases/`) to the root of the SD card. It is the start-up ROM (`SMCROM.DAT`, 16 KB)
followed by the kanji ROM (`KANJIROM.DAT`, 144 KB). The computer has no BASIC in ROM: it always starts from a
disk.

### Floppy disks

Choose D88 or 1DD images with *Floppy Drive A* and *Floppy Drive B*, and then *Reset*: the computer starts the
disk of drive A. Programs can write to the disks, but not format them: make a copy of an image instead.

Most games start by themselves. The disks with the Sony system show a menu with their programs: move with the
cursor keys and press Enter.

### Tapes

Choose a WAV file with *Load Tape*, start BASIC from a system disk and type `CLOAD "NAME"`, or `CLOAD ""` for the
next program. The computer starts and stops the tape, that loads at the original speed.

## Keyboard

The symbols are in the places of a US keyboard.

| Key | SMC-777 |
|---|---|
| F1 to F5 | Function keys |
| F6, F10 | RUB OUT |
| F11 | HOME |
| End | CLR |
| Right Alt, alone | Kana |
| Scroll Lock | LF |

## OSD

| Option | Notes |
|---|---|
| Floppy Drive A, B | the floppy disks (`.D88`, `.1DD`) |
| Floppy Speed | Fast turns and moves the drives 8 times faster |
| Load Tape | `.WAV` |
| Rewind Tape | goes back to the start |
| Tape Audio | to hear the tape |
| Joystick Port 2 | a joystick or the mouse, for SMC Paint |
| Scanlines | darkens alternate lines |
| Interlaced Text | how to show the 525 lines mode of the CP/M for the SMC-70 |
| RESET Key | the reset key of the computer, that keeps the memory |
| Reset | restarts the computer |

The LED lights while a file loads, a disk is read or written, or the tape plays.

## Changes from the Calypso core

- Safe writes to the SD card (`rtl/user_io_sd.v`): no write goes to a drive without an image, and one that was waiting when
  you change the disk is not done in the new one.
- HDMI output on the SiDi128 (`rtl/hdmi_sidi128.sv`, see above), with its own `vga_lines`.
- `rtl/vga_lines.sv` goes on by itself when the computer gives no lines, and has a version with 480 lines
  for the HDMI.
- Board top (`rtl/smc777_mist_top.sv`) for the four boards, chosen with a macro in each `.qsf`: 27 or 50 MHz
  clock, 6 or 8 bit VGA, I2S or sigma-delta audio.
- Clocks: 32.2 MHz from 50 MHz and 32.13 MHz from 27 MHz (32.16 on Calypso), and the one of the monitor always
  25/32 of it.
- No *Tape Input* option: these boards have no audio input.
- `SDRAM_CLK` is the memory clock inverted in the DDIO register of the pin; the SDRAM controller
  (`rtl/memory.sv`) takes the read data on the falling edge and registers it on the next rising
  one, without more latency. The model of the chip in `sim/` works the same way.
- `sim/build.sh` builds the simulation of the computer (GHDL and Verilator).

## Building

```
git clone --recursive https://github.com/rwmist-devel/SMC777_MiST.git
```

Each board has its project in `boards/<board>/` (`smc777_<board>.qpf`):

- Poseidon, SiDi128, SiDi: Quartus Prime Lite 17.0.
- MiST: Quartus II 13.1 (the last one with Cyclone III).

The PLLs (`pll.v` of each board) and the
`.qsf` files are generated by `tools/mkall.sh`. The timing constraints are common to
every board (`boards/smc777.sdc`).

GitHub Actions (`.github/workflows/build.yml`) compiles the four boards and keeps the
`.rbf` files as an artifact; a `v*` tag also creates a release.

## Credits

- **Manuel Teira (teiram)**: the Calypso core and its floppy controller.
- **JasonA-dev** and **Alan Steremberg**: the MiSTer core.
- **Daniel Wallner and others**: the T80.
- **mist-devel**: mist-modules and the MiST firmware.

## Thanks

- To the **[Retro-Wiki](https://www.retrowiki.es) FPGA-dev Team**.
- To **Ron (RetroCripta)**, for his ideas and for testing the builds.

## AI assistance and resources

Parts of this port were developed with the assistance of Claude (Anthropic): code,
simulation and documentation. Access was provided by
[Advanced Computer Trading, S.L.](https://www.actsl.com), which authorised its publication.
Design decisions, integration, hardware testing and the final review were done by the author.

## License

This program is free software: you can redistribute it and/or modify it under the terms of
the GNU General Public License as published by the Free Software Foundation, either version
3 of the License, or (at your option) any later version. See [LICENSE](LICENSE).

Version 3 is needed because the mist-modules files are GPL v3 or later. The top of the Calypso
core is GPL v2 or later; its other files have no notice (calypso-ports has no LICENSE
file), and third-party files keep their own notices. The ROMs of the computers, in
`releases/`, belong to their owners.

## Disclaimer

This project is provided "as is", without warranty of any kind. In no event shall the
authors be liable for any damage arising from its use; use it at your own risk.

---

Port by Shaeon (Carlos Palmero).
