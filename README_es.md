# Sony SMC-777 para MiST, SiDi, SiDi128 y Poseidon

[English version](README.md)

El Sony SMC-777, un ordenador doméstico japonés de 1983 con 64 KB de RAM, disquetera de 3,5", gráficos de
640x200 y 320x200, la placa de paleta de colores del SMC-777C, la ROM de kanji y el chip de sonido SN76489,
para las placas de la familia MiST.

Es el core para Calypso de Manuel Teira ([teiram/calypso-ports](https://github.com/teiram/calypso-ports/tree/master/smc777), versión 0.1), a partir del
[core de MiSTer](https://github.com/MiSTer-devel/SonySMC777_MiSTer) de JasonA-dev y Alan Steremberg.

| | Poseidon | SiDi128 | MiST | SiDi |
|---|---|---|---|---|
| FPGA | EP4CGX150 | 10CL120 | EP3C25 | EP4CE22 |
| Vídeo | VGA 6 bits | VGA 8 bits | VGA 6 bits | VGA 6 bits |
| Audio | I2S | I2S | sigma-delta | sigma-delta |
| HDMI | – | sí, con sonido | – | – |

La imagen para el monitor es de 640x480 a 60 Hz (31 kHz). Con el scandoubler desactivado en los
ajustes del firmware es la de 15 kHz, para una televisión.

## HDMI (SiDi128)

En la SiDi128 el core también saca la imagen por el conector HDMI (transmisor ITE IT6613), con
sonido: 640x480 a 60 Hz, también cuando la salida VGA va a 15 kHz.

- El ARM de la placa configura el transmisor por I2C 1-2 s después de cargar el core. El core
  espera en reset 2,5 s al encender (no tras el reset del OSD), para que su primera pantalla
  salga en la tele.
- La imagen del monitor y la del HDMI siguen en negro cuando el ordenador no da vídeo (en un
  reset, o antes de que un programa lo configure), así la tele no pierde el sincronismo.

## Estado

Compila y cumple tiempos en las cuatro placas (MiST con Quartus 13.1, las demás con 17.0):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 10.214 (41 %) | 10.141 (45 %) | 11.166 (9 %) | 10.149 (7 %) |
| Bloques de memoria M9K | 52 de 66 | 52 de 66 | 59 de 432 | 52 de 720 |
| Peor setup / hold | 12,95 / 0,14 ns | 11,50 / 0,14 ns | 11,65 / 0,09 ns | 12,13 / 0,10 ns |

En simulación el ordenador arranca, pide el disco a la unidad, lee sus primeros sectores y los ejecuta, y la imagen
para el monitor y para el HDMI tiene la temporización correcta. Aquí no se ha probado ningún disco con programas.
Falta probarlo en las placas: se agradecen los informes.

## Uso

Hay que copiar `SMC777.ROM` (en `releases/`) a la raíz de la SD. Es la ROM de arranque (`SMCROM.DAT`, 16 KB)
seguida de la de kanji (`KANJIROM.DAT`, 144 KB). El ordenador no tiene BASIC en ROM: siempre arranca de un disco.

### Disquetes

Se eligen imágenes D88 o 1DD con *Floppy Drive A* y *Floppy Drive B*, y después *Reset*: el ordenador arranca el
disco de la unidad A. Los programas pueden escribir en los discos, pero no formatearlos: en su lugar se copia una
imagen.

La mayoría de los juegos arrancan solos. Los discos con el sistema de Sony muestran un menú con sus programas:
se mueve con los cursores y se pulsa Enter.

### Cintas

Se elige un fichero WAV con *Load Tape*, se arranca el BASIC de un disco de sistema y se escribe
`CLOAD "NOMBRE"`, o `CLOAD ""` para el siguiente programa. El ordenador pone en marcha y para la cinta, que carga
a la velocidad original.

## Teclado

Los símbolos están en el sitio de un teclado US.

| Tecla | SMC-777 |
|---|---|
| F1 a F5 | Teclas de función |
| F6, F10 | RUB OUT |
| F11 | HOME |
| Fin | CLR |
| Alt derecha, sola | Kana |
| Bloq Despl | LF |

## OSD

| Opción | Notas |
|---|---|
| Floppy Drive A, B | los disquetes (`.D88`, `.1DD`) |
| Floppy Speed | Fast gira y mueve las unidades 8 veces más rápido |
| Load Tape | `.WAV` |
| Rewind Tape | vuelve al principio |
| Tape Audio | para oír la cinta |
| Joystick Port 2 | un joystick o el ratón, para SMC Paint |
| Scanlines | oscurece una línea de cada dos |
| Interlaced Text | cómo mostrar el modo de 525 líneas del CP/M del SMC-70 |
| RESET Key | la tecla de reset del ordenador, que conserva la memoria |
| Reset | reinicia el ordenador |

El LED se enciende mientras se carga un fichero, se lee o escribe un disco o suena la cinta.

## Cambios respecto al core de Calypso

- Escritura segura en la SD (`rtl/user_io_sd.v`): ninguna escritura va a una unidad sin imagen, y la que esté esperando al
  cambiar de disco no se hace en el nuevo.
- Salida HDMI en la SiDi128 (`rtl/hdmi_sidi128.sv`, ver arriba), con su propio `vga_lines`.
- `rtl/vga_lines.sv` sigue por su cuenta cuando el ordenador no da líneas, y tiene una versión de 480 líneas para
  el HDMI.
- Top de placa (`rtl/smc777_mist_top.sv`) para las cuatro placas, elegida con una macro en cada `.qsf`: reloj de 27
  o 50 MHz, VGA de 6 u 8 bits, audio I2S o sigma-delta.
- Relojes: 32,2 MHz desde 50 MHz y 32,13 MHz desde 27 MHz (32,16 en Calypso), y el del monitor siempre 25/32 de él.
- Sin la opción *Tape Input*: estas placas no tienen entrada de audio.
- `SDRAM_CLK` es el reloj de memoria invertido en el registro DDIO del pin; el controlador de la
  SDRAM (`rtl/memory.sv`) toma el dato leído en el flanco de bajada y lo registra en el siguiente
  de subida, sin más latencia. El modelo del chip en `sim/` funciona igual.
- `sim/build.sh` construye la simulación del ordenador (GHDL y Verilator).

## Compilar

```
git clone --recursive https://github.com/rwmist-devel/SMC777_MiST.git
```

Cada placa tiene su proyecto en `boards/<placa>/` (`smc777_<placa>.qpf`):

- Poseidon, SiDi128, SiDi: Quartus Prime Lite 17.0.
- MiST: Quartus II 13.1 (el último con Cyclone III).

Los PLL (`pll.v` de cada placa) y los
`.qsf` los genera `tools/mkall.sh`. Las restricciones de tiempos son comunes a todas las
placas (`boards/smc777.sdc`).

GitHub Actions (`.github/workflows/build.yml`) compila las cuatro placas y guarda los `.rbf`
como artefacto; una etiqueta `v*` crea además una release.

## Créditos

- **Manuel Teira (teiram)**: el core para Calypso y su controlador de disquetes.
- **JasonA-dev** y **Alan Steremberg**: el core de MiSTer.
- **Daniel Wallner y otros**: el T80.
- **mist-devel**: mist-modules y el firmware de MiST.

## Agradecimientos

- Al **[Retro-Wiki](https://www.retrowiki.es) FPGA-dev Team**.
- A **Ron (RetroCripta)**, por sus ideas y por probar las versiones.

## Ayuda de IA y recursos

Partes de este port se han desarrollado con la ayuda de Claude (Anthropic): código,
simulación y documentación. El acceso lo ha proporcionado
[Advanced Computer Trading, S.L.](https://www.actsl.com), que ha autorizado su publicación.
Las decisiones de diseño, la integración, las pruebas en hardware y la revisión final son
del autor.

## Licencia

Este programa es software libre: puedes redistribuirlo y/o modificarlo bajo los términos de
la Licencia Pública General GNU publicada por la Free Software Foundation, en su versión 3 o
(a tu elección) cualquier versión posterior. Ver [LICENSE](LICENSE).

Hace falta la versión 3 porque los ficheros de mist-modules son GPL v3 o posterior. El top del core
de Calypso es GPL v2 o posterior; sus demás ficheros no llevan aviso (calypso-ports no
tiene fichero LICENSE), y los de terceros mantienen sus propios avisos.
Las ROM de los ordenadores, en `releases/`, pertenecen a sus dueños.

## Exención de responsabilidad

Este proyecto se ofrece "tal cual", sin garantía de ningún tipo. Los autores no serán
responsables de ningún daño derivado de su uso; úsalo bajo tu propia responsabilidad.

---

Port de Shaeon (Carlos Palmero).
