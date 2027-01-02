# Progreso: Sony SMC-777 para la familia MiST

Organización: rwmist-devel. Origen: teiram/calypso-ports (commit 5ce3b43, 24/12/2026), smc777 v0.1;
submódulos SonySMC777_MiSTer@b46ba74, T80@f7f776b (teiram), mist-modules@d239442. No estaba en
mist-binaries ni en SiDi-FPGA (mirado el 25/12).

## Hecho (25/12)
- Relojes: el del monitor tiene que ser 25/32 exactos del core y salir del mismo PLL. 32,16 MHz no
  sale de 50 ni de 27 con esa condición: VCO de 805 (50 MHz) da 32,2 / 25,156 y de 803,25 (27 MHz),
  32,13 / 25,102. El Z80 de la máquina real va a 4,028 MHz (x8 = 32,2).
- SDRAM: SDRAM_CLK = reloj de la memoria invertido (DDIO); el dato se toma en el flanco de bajada y se
  pasa al de subida, sin latencia extra. El modelo del chip de sim/ va igual, en el flanco de bajada.
- rtl/vga_lines.sv: el barrido del monitor sigue solo, en negro, cuando el ordenador no da líneas
  (reset, o vídeo sin programar), con LINES_FREE líneas, para que la tele no pierda el sincronismo.
  Parámetro FULL: 480 líneas activas para el HDMI (la imagen tiene 400), con borde negro. El HDMI
  lleva su propia instancia con tv=0.
- hdmi_wait: reset de 2,5 s solo al encender, en la SiDi128.
- Sin Tape Input (no hay entrada de audio).

## Simulado (25/12)
- Banco de teiram adaptado (sim/build.sh). Sin disco, el IPL limpia la pantalla, pone el cursor y espera.
  Con un D88 en blanco lee 12 bloques y salta a lo leído. Sin errores del modelo de SDRAM.
- Imagen: 640x480 activos dentro de 800 x 524.
- No simulado: discos con programas (no tengo ninguno aquí), cintas, ratón, joystick.

- Compilación (25/12, Quartus 17.0.2; MiST con 13.1.4):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 10.195 (41 %) | 10.030 (45 %) | 11.083 (9 %) | 10.101 (7 %) |
| Bloques de memoria M9K | 52 de 66 | 52 de 66 | 59 de 432 | 52 de 720 |
| Peor setup / hold | 12,57 / 0,14 ns | 11,50 / 0,14 ns | 11,98 / 0,13 ns | 12,00 / 0,12 ns |

## Pendiente
- Pruebas en placa.

## 31/12/2026: escrituras en la SD
- rtl/user_io_sd.v (el de SharpMZ800_MiST): fija la imagen y el bloque 3 relojes antes de dar la orden al ARM, convierte en
  lectura una escritura a una unidad sin fichero (el firmware escribiría en la propia tarjeta si es la 0) y anula la que
  esté esperando si cambia el disco.
- floppy.sv (el de SharpMZ800_MiST): si se cambia el disco en mitad de una escritura, el resto no va al nuevo.
- Simulado con un D88 en blanco: lee los mismos 12 bloques y la imagen es idéntica a la de antes.
- Compilación (31/12, Quartus 17.0.2; MiST con 13.1.4):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 10.214 (41 %) | 10.141 (45 %) | 11.166 (9 %) | 10.149 (7 %) |
| Bloques de memoria M9K | 52 de 66 | 52 de 66 | 59 de 432 | 52 de 720 |
| Peor setup / hold | 12,95 / 0,14 ns | 11,50 / 0,14 ns | 11,65 / 0,09 ns | 12,13 / 0,10 ns |

## 2/1/2027: user_io_sd.v, montaje justo antes de la escritura
- `rtl/user_io_sd.v` pasa a ser el mismo que el de los demás cores (QX10_MiST, 1/1/2027): anula también una escritura pedida
  en los tres relojes que siguen al montaje de otro disco, antes de que el core pueda saberlo. Es un caso muy improbable.
- Sin prueba propia de la SD en este repositorio: el módulo está probado en los demás cores (`sim/sd/` de QX10_MiST).

- Compilación (2/1/2027, Quartus 17.0.2; MiST con 13.1.4):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 10.268 (42 %) | 10.130 (45 %) | 11.125 (9 %) | 10.164 (7 %) |
| Bloques de memoria M9K | 52 de 66 | 52 de 66 | 59 de 432 | 52 de 720 |
| Peor setup / hold | 12,88 / 0,14 ns | 11,50 / 0,13 ns | 12,26 / 0,12 ns | 12,83 / 0,11 ns |
