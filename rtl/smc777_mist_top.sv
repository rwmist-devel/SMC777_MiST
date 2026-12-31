//============================================================================
//  Sony SMC-777 for the MiST family of boards (MiST, SiDi, SiDi128, Poseidon).
//
//  From the Calypso core by Manuel Teira (teiram/calypso-ports, smc777).
//  Adapted to these boards by Shaeon (Carlos Palmero).
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//
//  You should have received a copy of the GNU General Public License along
//  with this program; if not, write to the Free Software Foundation, Inc.,
//  51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
//============================================================================
`default_nettype none

// The board is chosen with a macro in its .qsf: MIST, SIDI, SIDI128 or POSEIDON.
//   - MiST and SiDi: 27 MHz clock, 6-bit VGA, sigma-delta audio.
//   - SiDi128: 50 MHz, 8-bit VGA, I2S, HDMI.
//   - Poseidon: 50 MHz, 6-bit VGA, I2S.
`ifdef MIST
`define CLOCK_IN_27
`endif
`ifdef SIDI
`define CLOCK_IN_27
`endif

module smc777_mist_top(
`ifdef CLOCK_IN_27
    input CLOCK_27,
`else
    input CLOCK_50,
`endif

    output LED,
    output [VGA_BITS-1:0] VGA_R,
    output [VGA_BITS-1:0] VGA_G,
    output [VGA_BITS-1:0] VGA_B,
    output VGA_HS,
    output VGA_VS,

    input SPI_SCK,
    inout SPI_DO,
    input SPI_DI,
    input SPI_SS2,
    input SPI_SS3,
    input CONF_DATA0,

`ifdef I2S_AUDIO
    output I2S_BCK,
    output I2S_LRCK,
    output I2S_DATA,
`endif
`ifdef USE_HDMI
    output HDMI_RST,
    output [7:0] HDMI_R,
    output [7:0] HDMI_G,
    output [7:0] HDMI_B,
    output HDMI_HS,
    output HDMI_VS,
    output HDMI_DE,
    output HDMI_PCLK,
    inout HDMI_SDA,
    inout HDMI_SCL,
    output HDMI_MCLK,
    output HDMI_BCK,
    output HDMI_LRCK,
    output HDMI_SDATA,
`endif
`ifdef DELTASIGMA_AUDIO
    output AUDIO_L,
    output AUDIO_R,
`endif

    output [12:0] SDRAM_A,
    inout [15:0] SDRAM_DQ,
    output SDRAM_DQML,
    output SDRAM_DQMH,
    output SDRAM_nWE,
    output SDRAM_nCAS,
    output SDRAM_nRAS,
    output SDRAM_nCS,
    output [1:0] SDRAM_BA,
    output SDRAM_CLK,
    output SDRAM_CKE
);



`ifdef VGA_8BIT
localparam VGA_BITS = 8;
`else
localparam VGA_BITS = 6;
`endif

`ifdef CLOCK_IN_27
wire clk_in = CLOCK_27;
`else
wire clk_in = CLOCK_50;
`endif


`ifdef BIG_OSD
localparam bit BIG_OSD = 1;
`define SEP "-;",
`else
localparam bit BIG_OSD = 0;
`define SEP
`endif

// SiDi128: HDMI through the IT6613, configured by the ARM (rtl/hdmi_sidi128.sv)
`ifdef USE_HDMI
localparam bit HDMI = 1;
`else
localparam bit HDMI = 0;
`endif

// The LED lights while a file loads, a disk is read or written, or the tape plays
assign LED = ~(ioctl_download | floppy_busy | tape_playing);

`include "build_id.v"
localparam CONF_STR = {
    "SMC777;;",
    `SEP
    "S0U,D881DD,Floppy Drive A;",
    "S1U,D881DD,Floppy Drive B;",
    "O2,Floppy Speed,Original,Fast;",
    `SEP
    "S2U,WAV,Load Tape;",
    "T3,Rewind Tape;",
    "O5,Tape Audio,Off,On;",
    `SEP
    "O6,Joystick Port 2,Joystick,Mouse;",
    "O78,Scanlines,Off,25%,50%,75%;",
    "O9,Interlaced Text,SMC-777,SMC-70;",
    `SEP
    "T1,RESET Key;",
    "T0,Reset;",
    "V,v",`BUILD_DATE
};

/////////////////  CLOCKS  ////////////////////////

wire clk_sys; // 32.2 MHz, 8 times the CPU and 2 times the dot clock
wire clk_pixel; // 25.16 MHz, 25/32 of the other
wire pll_locked;

pll pll(
    .inclk0(clk_in),
    .c0(clk_sys),
    .c1(clk_pixel),
    .locked(pll_locked)
);

/////////////////  IO  ///////////////////////////

wire [31:0] status;
wire [1:0] buttons;

wire [31:0] joy0;
wire [31:0] joy1;

wire ioctl_download;
wire [7:0] ioctl_index;
wire ioctl_wr;
wire [24:0] ioctl_addr;
wire [7:0] ioctl_dout;
wire scandoubler_disable;
wire no_csync;
wire ypbpr;

wire key_pressed;
wire [7:0] key_code;
wire key_strobe;
wire key_extended;

wire [8:0] mouse_x;
wire [8:0] mouse_y;
wire [7:0] mouse_flags;
wire mouse_strobe;

wire [31:0] sd_lba;
wire [2:0] sd_rd;
wire [2:0] sd_wr;
wire sd_ack;
wire [8:0] sd_buff_addr;
wire [7:0] sd_buff_dout;
wire [7:0] sd_buff_din;
wire sd_buff_wr;
wire [2:0] img_mounted;
wire [63:0] img_size;

`ifdef USE_HDMI
wire i2c_start;
wire i2c_read;
wire [6:0] i2c_addr;
wire [7:0] i2c_subaddr;
wire [7:0] i2c_dout;
wire [7:0] i2c_din;
wire i2c_ack;
wire i2c_end;
`endif

user_io_sd #(
    .STRLEN($size(CONF_STR)>>3),
    .SD_IMAGES(3),
    .FEATURES(32'h0 | (BIG_OSD << 13) | (HDMI << 14)))
user_io(
`ifdef USE_HDMI
    .i2c_start(i2c_start),
    .i2c_read(i2c_read),
    .i2c_addr(i2c_addr),
    .i2c_subaddr(i2c_subaddr),
    .i2c_dout(i2c_dout),
    .i2c_din(i2c_din),
    .i2c_ack(i2c_ack),
    .i2c_end(i2c_end),
`endif
    .clk_sys(clk_sys),
    .clk_sd(clk_sys),
    .SPI_SS_IO(CONF_DATA0),
    .SPI_CLK(SPI_SCK),
    .SPI_MOSI(SPI_DI),
    .SPI_MISO(SPI_DO),

    .conf_str(CONF_STR),
    .status(status),
    .scandoubler_disable(scandoubler_disable),
    .ypbpr(ypbpr),
    .no_csync(no_csync),
    .buttons(buttons),

    .sd_conf(1'b0),
    .sd_sdhc(1'b1),
    .sd_lba(sd_lba),
    .sd_rd(sd_rd),
    .sd_wr(sd_wr),
    .sd_ack(sd_ack),
    .sd_buff_addr(sd_buff_addr),
    .sd_dout(sd_buff_dout),
    .sd_din(sd_buff_din),
    .sd_dout_strobe(sd_buff_wr),

    .img_mounted(img_mounted),
    .img_size(img_size),

    .key_strobe(key_strobe),
    .key_code(key_code),
    .key_pressed(key_pressed),
    .key_extended(key_extended),

    .mouse_x(mouse_x),
    .mouse_y(mouse_y),
    .mouse_flags(mouse_flags),
    .mouse_strobe(mouse_strobe),

    .joystick_0(joy0),
    .joystick_1(joy1)
);

data_io data_io(
    .clk_sys(clk_sys),
    .SPI_SCK(SPI_SCK),
    .SPI_SS2(SPI_SS2),

    .SPI_SS4(1'b1),

    .SPI_DI(SPI_DI),
    .SPI_DO(SPI_DO),

    .clkref_n(1'b0),
    .ioctl_download(ioctl_download),
    .ioctl_index(ioctl_index),
    .ioctl_wr(ioctl_wr),
    .ioctl_addr(ioctl_addr),
    .ioctl_dout(ioctl_dout)
);

/////////////////  DISKS AND TAPE  ////////////////

wire [31:0] tape_lba;
wire tape_rd;
wire tape_ack;
wire [31:0] fd_lba;
wire [1:0] fd_rd;
wire [1:0] fd_wr;
wire [7:0] fd_din;
wire fd_ack;
wire floppy_busy;

sd_mux sd_mux(
    .clk(clk_sys),
    .tape_lba(tape_lba),
    .tape_rd(tape_rd),
    .tape_ack(tape_ack),
    .fd_lba(fd_lba),
    .fd_rd(fd_rd),
    .fd_wr(fd_wr),
    .fd_din(fd_din),
    .fd_ack(fd_ack),
    .sd_lba(sd_lba),
    .sd_rd(sd_rd),
    .sd_wr(sd_wr),
    .sd_din(sd_buff_din),
    .sd_ack(sd_ack)
);

wire tape_motor;
wire tape_level;
wire tape_loaded;
wire tape_playing;
reg old_rewind;

always @(posedge clk_sys) begin
    old_rewind <= status[3];
end

smc777_tape #(
    .CLK_HZ(32_200_000),
    .TURBO(1))
smc777_tape(
    .clk(clk_sys),
    .rewind(status[3] & ~old_rewind),
    .motor(tape_motor),
    .turbo_req(1'b0),

    .img_mounted(img_mounted[2]),
    .img_size(img_size),
    .sd_lba(tape_lba),
    .sd_rd(tape_rd),
    .sd_ack(tape_ack),
    .sd_buff_addr(sd_buff_addr),
    .sd_buff_dout(sd_buff_dout),
    .sd_buff_wr(sd_buff_wr),

    .level(tape_level),
    .loaded(tape_loaded),
    .playing(tape_playing),
    .turbo(),
    .ready(),
    .bad(),
    .underflow(),
    .rate(),
    .position(),
    .length()
);

/////////////////  RESET  /////////////////////////

// SiDi128: the ARM configures the HDMI 1-2 s after loading the core
`ifdef USE_HDMI
wire hdmi_busy;
hdmi_wait #(32'd80500000) hdmi_wait(  // 2.5 s
    .clk(clk_sys),
    .locked(pll_locked),
    .busy(hdmi_busy)
);
`else
wire hdmi_busy = 1'b0;
`endif

// The computer waits for its ROM
reg rom_loaded = 1'b0;
reg old_download = 1'b0;
wire rom_download = ioctl_download & ioctl_index == 8'd0;

always @(posedge clk_sys) begin
    old_download <= rom_download;
    if (old_download & ~rom_download)
        rom_loaded <= 1'b1;
end

wire reset = status[0] | status[1] | buttons[1] | ~pll_locked | hdmi_busy | rom_download | ~rom_loaded;

/////////////////  MEMORY  ////////////////////////

wire mem_rd;
wire mem_wr;
wire mem_rom;
wire [15:0] mem_addr;
wire [7:0] mem_din;
wire [7:0] mem_dout;
wire kanji_rd;
wire [17:0] kanji_addr;

// SDRAM_CLK is clk_sys inverted, from the DDIO register of the pin: the chip
// takes commands and data half a cycle after they leave
altddio_out #(
    .extend_oe_disable("OFF"),
    .invert_output("OFF"),
    .lpm_hint("UNUSED"),
    .lpm_type("altddio_out"),
    .oe_reg("UNREGISTERED"),
    .power_up_high("OFF"),
    .width(1))
sdramclk_ddr(
    .datain_h(1'b0),
    .datain_l(1'b1),
    .outclock(clk_sys),
    .dataout(SDRAM_CLK),
    .aclr(1'b0),
    .aset(1'b0),
    .oe(1'b1),
    .outclocken(1'b1),
    .sclr(1'b0),
    .sset(1'b0)
);

memory memory(
    .clk(clk_sys),
    .init(~pll_locked),

    .rd(mem_rd),
    .wr(mem_wr),
    .rom(mem_rom),
    .addr(mem_addr),
    .din(mem_din),
    .dout(mem_dout),
    .kanji_rd(kanji_rd),
    .kanji_addr(kanji_addr),

    .load_wr(rom_download & ioctl_wr & ioctl_addr < 25'h27400),
    .load_addr(ioctl_addr[17:0]),
    .load_din(ioctl_dout),

    .SDRAM_A(SDRAM_A),
    .SDRAM_DQ(SDRAM_DQ),
    .SDRAM_DQML(SDRAM_DQML),
    .SDRAM_DQMH(SDRAM_DQMH),
    .SDRAM_nCS(SDRAM_nCS),
    .SDRAM_nRAS(SDRAM_nRAS),
    .SDRAM_nCAS(SDRAM_nCAS),
    .SDRAM_nWE(SDRAM_nWE),
    .SDRAM_BA(SDRAM_BA),
    .SDRAM_CKE(SDRAM_CKE)
);

///////////////////   CORE   ///////////////////

wire ce_pix;
wire [7:0] R;
wire [7:0] G;
wire [7:0] B;
wire core_hblank;
wire core_vblank;
wire [15:0] audio;
wire caps_led;
wire kana_led;

// As the ps2_key and ps2_mouse of MiSTer: the last bit changes with each event.
// The io controller does not send any key with the OSD open, not even that a key is released, and
// the keyboard would repeat it all the time: F12 and App never get here, and all the keys are
// released when the OSD opens. Scroll Lock is the LF key, that was in F12.
wire osd_open;
wire osd_key = key_extended ? key_code == 8'h2f : key_code == 8'h07;
reg [2:0] osd_open_r = 3'd0;
reg releasing = 1'b0;
reg [8:0] release_code = 9'd0;
reg [10:0] ps2_key = 11'd0;
reg [24:0] ps2_mouse = 25'd0;

always @(posedge clk_sys) begin
    osd_open_r <= {osd_open_r[1:0], osd_open};
    if (osd_open_r[1] & ~osd_open_r[2])
        releasing <= 1'b1;
    if (releasing) begin
        ps2_key <= {~ps2_key[10], 1'b0, release_code};
        release_code <= release_code + 9'd1;
        if (&release_code)
            releasing <= 1'b0;
    end else if (key_strobe & ~osd_key) begin
        ps2_key <= {~ps2_key[10], key_pressed, key_extended, key_code == 8'h7e ? 8'h07 : key_code};
    end
    if (mouse_strobe)
        ps2_mouse <= {~ps2_mouse[24], mouse_y[7:0], mouse_x[7:0], mouse_flags};
end

smc777 #(
    .CLK_MUL(1))
smc777(
    .clk_sys(clk_sys),
    .reset(reset),
    .reset_warm(status[1]),
    .border_en(1'b0),
    .smc70_il(status[9]),

    .ps2_key(ps2_key),
    .joy0(joy0[5:0]),
    .joy1(joy1[5:0]),
    .mouse_en(status[6]),
    .ps2_mouse(ps2_mouse),

    .mem_rd(mem_rd),
    .mem_wr(mem_wr),
    .mem_rom(mem_rom),
    .mem_addr(mem_addr),
    .mem_din(mem_din),
    .mem_dout(mem_dout),
    .kanji_rd(kanji_rd),
    .kanji_addr(kanji_addr),

    .ce_pix(ce_pix),
    .R(R),
    .G(G),
    .B(B),
    .HSync(),
    .VSync(),
    .HBlank(core_hblank),
    .VBlank(core_vblank),

    .audio_l(audio),
    .audio_r(),

    .tape_in(tape_loaded & tape_level),
    .tape_motor(tape_motor),
    .tape_out(),
    .cpu_turbo(1'b0),
    .tape_audio(status[5]),

    .fdd_fast(status[2]),
    .img_mounted(img_mounted[1:0]),
    .img_size(img_size),
    .sd_lba(fd_lba),
    .sd_rd(fd_rd),
    .sd_wr(fd_wr),
    .sd_ack(fd_ack),
    .sd_buff_addr(sd_buff_addr),
    .sd_buff_dout(sd_buff_dout),
    .sd_buff_din(fd_din),
    .sd_buff_wr(sd_buff_wr),
    .fdd_busy(floppy_busy),

    .caps_led(caps_led),
    .kana_led(kana_led),

    .cpu_addr(),
    .cpu_ce(),
    .cpu_m1_n(),
    .dbg_io_wr(),
    .dbg_io_rd(),
    .dbg_io_port(),
    .dbg_io_data()
);

///////////////////   VIDEO   ///////////////////

// the monitor has its own clock, see vga_lines.sv
wire [3:0] red;
wire [3:0] green;
wire [3:0] blue;
wire hsync;
wire vsync;
wire hblank;
wire vblank;

vga_lines vga_lines(
    .clk(clk_sys),
    .ce(ce_pix),
    .hblank(core_hblank),
    .vblank(core_vblank),
    .color({R[7:4], G[7:4], B[7:4]}),

    .clk_pixel(clk_pixel),
    .tv(scandoubler_disable),
    .scanlines(status[8:7]),

    .hs(hsync),
    .vs(vsync),
    .hb(hblank),
    .vb(vblank),
    .r(red),
    .g(green),
    .b(blue)
);

mist_video #(
    .COLOR_DEPTH(4),
    .SD_HCNT_WIDTH(10),
    .USE_BLANKS(1'b1),
    .OSD_COLOR(3'b001),
    .OUT_COLOR_DEPTH(VGA_BITS),
    .BIG_OSD(BIG_OSD))
mist_video(
    .clk_sys(clk_pixel),
    .SPI_SCK(SPI_SCK),
    .SPI_SS3(SPI_SS3),
    .SPI_DI(SPI_DI),

    .R(red),
    .G(green),
    .B(blue),
    .HBlank(hblank),
    .VBlank(vblank),
    .HSync(hsync),
    .VSync(vsync),

    .VGA_R(VGA_R),
    .VGA_G(VGA_G),
    .VGA_B(VGA_B),
    .VGA_VS(VGA_VS),
    .VGA_HS(VGA_HS),

    // the lines come already doubled
    .ce_divider(3'd1),
    .scandoubler_disable(1'b1),
    .no_csync(no_csync | ~scandoubler_disable),
    .scanlines(2'd0),
    .ypbpr(ypbpr),
    .osd_enable(osd_open)
);

// HDMI: a raster of its own, always 640x480 (800 x 524 clocks, 60 Hz), whatever the 15/31 kHz
// option of the VGA output is
`ifdef USE_HDMI
wire hdmi_hsync;
wire hdmi_vsync;
wire hdmi_hblank;
wire hdmi_vblank;
wire [3:0] hdmi_red;
wire [3:0] hdmi_green;
wire [3:0] hdmi_blue;

vga_lines #(.FULL(1)) hdmi_lines(
    .clk(clk_sys),
    .ce(ce_pix),
    .hblank(core_hblank),
    .vblank(core_vblank),
    .color({R[7:4], G[7:4], B[7:4]}),

    .clk_pixel(clk_pixel),
    .tv(1'b0),
    .scanlines(status[8:7]),

    .hs(hdmi_hsync),
    .vs(hdmi_vsync),
    .hb(hdmi_hblank),
    .vb(hdmi_vblank),
    .r(hdmi_red),
    .g(hdmi_green),
    .b(hdmi_blue)
);

hdmi_sidi128 #(
    .COLOR_DEPTH(4),
    .SD_HCNT_WIDTH(10),
    .USE_BLANKS(1'b1),
    .OSD_COLOR(3'b001),
    .BIG_OSD(BIG_OSD),
    .IO_CLK_FREQ(32_200_000))
hdmi(
    .clk_io(clk_sys),
    .i2c_start(i2c_start),
    .i2c_read(i2c_read),
    .i2c_addr(i2c_addr),
    .i2c_subaddr(i2c_subaddr),
    .i2c_dout(i2c_dout),
    .i2c_din(i2c_din),
    .i2c_ack(i2c_ack),
    .i2c_end(i2c_end),

    .clk_vid(clk_pixel),
    .SPI_SCK(SPI_SCK),
    .SPI_SS3(SPI_SS3),
    .SPI_DI(SPI_DI),
    .scanlines(2'd0),
    .ce_divider(3'd1),
    .scandoubler_disable(1'b1),
    .R(hdmi_red),
    .G(hdmi_green),
    .B(hdmi_blue),
    .HBlank(hdmi_hblank),
    .VBlank(hdmi_vblank),
    .HSync(hdmi_hsync),
    .VSync(hdmi_vsync),

    .i2s_bck(I2S_BCK),
    .i2s_lrck(I2S_LRCK),
    .i2s_data(I2S_DATA),

    .HDMI_RST(HDMI_RST),
    .HDMI_R(HDMI_R),
    .HDMI_G(HDMI_G),
    .HDMI_B(HDMI_B),
    .HDMI_HS(HDMI_HS),
    .HDMI_VS(HDMI_VS),
    .HDMI_DE(HDMI_DE),
    .HDMI_PCLK(HDMI_PCLK),
    .HDMI_SDA(HDMI_SDA),
    .HDMI_SCL(HDMI_SCL),
    .HDMI_MCLK(HDMI_MCLK),
    .HDMI_BCK(HDMI_BCK),
    .HDMI_LRCK(HDMI_LRCK),
    .HDMI_SDATA(HDMI_SDATA)
);
`endif

///////////////////   AUDIO   ///////////////////

`ifdef I2S_AUDIO
i2s i2s(
    .reset(1'b0),
    .clk(clk_sys),
    .clk_rate(32'd32_200_000),

    .sclk(I2S_BCK),
    .lrclk(I2S_LRCK),
    .sdata(I2S_DATA),

    .left_chan(audio),
    .right_chan(audio)
);
`endif

`ifdef DELTASIGMA_AUDIO
dac #(.C_bits(16)) dac_l(
    .clk_i(clk_sys),
    .res_n_i(1'b1),
    .dac_i({~audio[15], audio[14:0]}),
    .dac_o(AUDIO_L)
);
assign AUDIO_R = AUDIO_L;
`endif

endmodule
