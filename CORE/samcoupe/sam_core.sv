//============================================================================
//
//  SAM Coupe para MEGA65 (MiSTer2MEGA65)
//
//  Derivado de SAMCoupe.sv del core de MiSTer:
//  SAM Coupe replica for MiSTer, Copyright (C) 2017-2019 Sorgelig
//
//  Cambios de 2026 para el port a MEGA65:
//   - Se elimina todo lo especifico de MiSTer (hps_io, PLL, OSD, escalado).
//   - RAM de 512 KB en block RAM (sam_ram) en lugar de SDRAM. Sin RAM externa.
//   - ROM cargada con $readmemh.
//   - El teclado llega ya como matriz (key_data_i) desde keyboard.vhd.
//   - Sin SID, raton ni disquetera por ahora.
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
//============================================================================

// Otros ficheros del proyecto dejan activo `default_nettype none; aqui se restablece.
`default_nettype wire

module sam_core
(
	input         clk_sys,        // 96 MHz
	input         reset_i,

	// Configuracion
	input   [2:0] cpu_speed_i,    // 0=normal, 1=6MHz, 2=9.6MHz, 3=12MHz, 4=24MHz
	input   [1:0] zx_speed_i,     // 0=emulado, 1=completo, 2=real

	// Video (15 kHz, PAL, 12 MHz de pixel)
	output        ce_pix_o,       // 12 MHz
	output        ce_pix2x_o,     // 24 MHz (pixel tras el scandoubler)
	output  [7:0] video_r_o,
	output  [7:0] video_g_o,
	output  [7:0] video_b_o,
	output        video_hs_o,
	output        video_vs_o,
	output        video_hblank_o,
	output        video_vblank_o,

	// Audio (PCM con signo)
	output [15:0] audio_l_o,
	output [15:0] audio_r_o,

	// Teclado: la matriz se resuelve fuera
	output  [7:0] kbd_row_o,      // addr[15:8] de la CPU
	input   [7:0] key_data_i,     // activo a nivel bajo
	input         nmi_i,

	// Joysticks, formato MiSTer: 0=derecha 1=izquierda 2=abajo 3=arriba 4=fuego
	input   [5:0] joystick_0,
	input   [5:0] joystick_1
);

// ---------------------------------------------------------------------------
// Declaraciones adelantadas. El original usa muchas senales antes de declararlas,
// cosa que Quartus admite; aqui se declaran todas arriba por portabilidad a Vivado.
// ---------------------------------------------------------------------------
reg  ce_6mp;
reg  ce_6mn;
reg  ce_24m;
reg turbo_boot = 0;
reg  ram_wait, io_wait;
wire [15:0] addr;
wire        nM1;
wire        nMREQ;
wire        nIORQ;
wire        nRD;
wire        nWR;
wire        nRFSH;
wire reset;
wire cold_reset;
wire port_rd;
reg init_reset = 1;
wire ram_busy;
wire [7:0] ram_dout;
reg [7:0] bios_dout;
reg  [7:0] ext_c;
reg  [7:0] ext_d;
wire ext_ena;
wire [4:0] page_ab;
wire rom0_sel;
wire rom1_sel;
wire ram_wp;
wire [4:0] page_cd;
wire ext_ram;
wire kbdr_sel;
reg [7:0] asic_dout;
reg        INT_midi;
wire tape_in;
reg [7:0] vox_l, vox_r;
wire [18:0] vram_addr1;
wire [18:0] vram_addr2;
wire        vram_rd;
wire [15:0] vram_dout1;
wire [15:0] vram_dout2;
wire  [7:0] vid_dout;
wire        vid_sel;
wire soff;
wire        INT_line;
wire        INT_frame;
wire        mem_contention;
wire        io_contention;
wire  [1:0] video_mode;
wire  [7:0] key_data;
wire kjoy_sel;
wire fdd1_io;
wire  [7:0] fdd1_dout;
wire  [7:0] fdd2_dout;

assign kbd_row_o   = addr[15:8];
assign ce_pix_o    = ce_6mp | ce_6mn;
assign ce_pix2x_o  = ce_24m;

// Bits de "status" que usaba el menu de MiSTer
wire [31:0] status;
assign status[0]     = 0;
assign status[4:1]   = 0;
assign status[5]     = 1;              // RAM externa desactivada
assign status[7:6]   = 0;
assign status[10:8]  = cpu_speed_i;
assign status[12:11] = zx_speed_i;
assign status[31:13] = 0;

////////////////////   CLOCKS   ///////////////////
reg  ce_1m;
reg  ce_psg;   //8MHz
reg  cpu_en;
reg  cpu_p;
reg  cpu_n;

wire ce_cpu_p = cpu_en & cpu_p;
wire ce_cpu_n = cpu_en & cpu_n;

reg [2:0] req_speed, cpu_speed = 0;
always_comb begin
	casex({turbo_boot, !video_mode && (status[12:11] == 2)})
		'b1X: req_speed = 5;
		'b01: req_speed = 0;
		'b00: req_speed = 3'd1 + status[10:8];
	default: req_speed = 1;
	endcase
end

always @(posedge clk_sys) begin
	reg old_rd, skip;
	old_rd <= port_rd;

	if(reset) {skip,turbo_boot} <= 1;
	else if(~old_rd & port_rd & kbdr_sel) begin
		skip <= 1;
		if(skip) turbo_boot <= 0;
	end
end

localparam logic [4:0] cpu_max[6] = '{26, 15, 15, 9, 7, 3};
localparam logic [4:0] cpu_mid[6] = '{13,  8,  8, 5, 4, 2};

wire  [4:0] hid_data;

// Contadores del divisor de reloj (en el original eran variables locales del always)
reg [3:0] counter = 0;
reg [3:0] psg_div = 0;
reg [4:0] cpu_div = 0;
reg [6:0] meg_div = 0;
reg       cnt_en  = 1;

always @(posedge clk_sys) begin
	reg       skip;

	counter <=  counter + 1'd1;
	ce_24m  <= !counter[1:0];
	ce_6mp  <= !counter[3] & !counter[2:0];
	ce_6mn  <=  counter[3] & !counter[2:0];

	{cpu_p, cpu_n} <= 0;
	if(cnt_en & ~(ram_busy & (cpu_speed >= 3) & (cpu_div == (cpu_mid[cpu_speed])))) begin
		cpu_div <= cpu_div + 1'd1;
		if(cpu_div >= cpu_max[cpu_speed]) cpu_div <= 0;

		if(!cpu_div) cpu_en <= ~((cpu_speed == 1) & (ram_wait | io_wait));

		cpu_p <= (cpu_div == 0);
		cpu_n <= (cpu_div == cpu_mid[cpu_speed]);
	end

	if((cpu_speed != req_speed) & nWR & nRD & ce_cpu_p) begin
		cpu_div <= 1;
		cnt_en  <= 0;
		skip    <= 0;
	end

	if(~cnt_en & !counter) begin
		skip <= 1;
		if(skip) begin
			cpu_speed <= req_speed;
			cnt_en    <= 1;
		end
	end

	psg_div <= psg_div + 1'd1;
	if(psg_div == 11) psg_div <= 0;
	ce_psg  <= !psg_div;

	meg_div <= meg_div + 1'd1;
	if(meg_div == 95) meg_div <= 0;
	ce_1m  <= !meg_div;
end

// Contention model
wire ram_acc = ~nMREQ & nRFSH & ~rom0_sel & ~rom1_sel & ~ext_ram;
wire io_acc  = ~nIORQ & ~(nRD & nWR) & nM1 & &addr[7:3];

always @(posedge clk_sys) begin
	reg old_ram, old_io, old_memcont, old_iocont;

	old_ram <= ram_acc;
	if(~old_ram & ram_acc & mem_contention) ram_wait <= 1;

	old_memcont <= mem_contention;
	if(~mem_contention & old_memcont) ram_wait <= 0;

	old_io  <= io_acc;
	if(~old_io & io_acc & io_contention) io_wait <= 1;

	old_iocont  <= io_contention;
	if(~io_contention & old_iocont) io_wait <= 0;
end



///////////////////   CPU   ///////////////////
logic [7:0] cpu_din;
wire  [7:0] cpu_dout;
reg         nINT;
assign reset = reset_i | cold_reset;
assign cold_reset = init_reset;
wire        port_we    = ~nIORQ & ~nWR & nM1;
assign port_rd = ~nIORQ & ~nRD & nM1;

always @(posedge clk_sys) if(ce_cpu_p) nINT <= ~(INT_line | INT_frame | INT_midi);

T80pa cpu
(
	.RESET_n(~reset),
	.CLK(clk_sys),
	.CEN_p(ce_cpu_p),
	.CEN_n(ce_cpu_n),
	.WAIT_n(1),
	.INT_n(nINT),
	.NMI_n(~nmi_i),
	.BUSRQ_n(1),
	.M1_n(nM1),
	.MREQ_n(nMREQ),
	.IORQ_n(nIORQ),
	.RD_n(nRD),
	.WR_n(nWR),
	.RFSH_n(nRFSH),
	.A(addr),
	.DO(cpu_dout),
	.DI(cpu_din),
	.HALT_n(),
	.BUSAK_n(),
	.OUT0(1'b0),
	.REG(),
	.DIRSet(1'b0),
	.DIR(212'd0)
);

always_comb begin
	casex({nMREQ, rom0_sel | rom1_sel, ~nM1 | nIORQ | nRD})
	    'b011: cpu_din = bios_dout;
	    'b001: cpu_din = ext_ena ? ram_dout : 8'hFF;
	    'b1X0: cpu_din = asic_dout;
	  default: cpu_din = 8'hFF;
	endcase
end

always @(posedge clk_sys) begin
	reg old_rst;
	old_rst <= reset_i;
	if(old_rst & ~reset_i) init_reset <= 0;
end



//////////////////   MEMORY   //////////////////
logic [8:0] ram_page;
always_comb begin
	casex({ext_ram, addr[15:14]})
		'b1_X0: ram_page = {    1'b1, ext_c };
		'b1_X1: ram_page = {    1'b1, ext_d };
		'b0_00: ram_page = { page_ab        };
		'b0_01: ram_page = { page_ab + 1'b1 };
		'b0_10: ram_page = { page_cd        };
		'b0_11: ram_page = { page_cd + 1'b1 };
	endcase
end

assign ram_busy = 0; // la block RAM responde en un ciclo

wire [22:0] ram_addr = {ram_page, addr[13:0]};

// 512 KB internos en block RAM. La RAM externa (bit 22) no esta implementada:
// ext_dis vale siempre 1, asi que esos accesos nunca llegan aqui.
sam_ram ram
(
	.clk(clk_sys),
	.addr(ram_addr[18:0]),
	.dout(ram_dout),
	.din(cpu_dout),
	.we(~(rom0_sel | rom1_sel | ram_wp) & ~nMREQ & ~nWR & ~ext_ram),

	.vid_addr1(vram_addr1),
	.vid_addr2(vram_addr2),
	.vid_data1(vram_dout1),
	.vid_data2(vram_dout2),
	.vid_rd(vram_rd)
);

reg [7:0] bios[0:32767];
initial $readmemh("sam_rom.hex", bios);
always @(posedge clk_sys) bios_dout <= bios[{addr[15], addr[13:0]}];



//////////////////////  EXT.RAM  ////////////////////
reg        ext_dis;
assign ext_ena = ~(ext_ram & ext_dis);

wire       ext_c_sel = (addr[7:0] == 128);
wire       ext_d_sel = (addr[7:0] == 129);

always @(posedge clk_sys) begin
	reg old_we;
	old_we <= port_we;
	if(port_we & ~old_we) begin
		if(ext_c_sel) ext_c <= cpu_dout;
		if(ext_d_sel) ext_d <= cpu_dout;
	end

	if(reset) ext_dis <= status[5];
end



////////////////////  ASIC PORTS  ///////////////////
reg  [7:0] brdr;
wire       ear_out  = brdr[4];
wire       mic_out  = 0; // brdr[3]; it seems not used in SAM Coupe.

reg  [7:0] lmpr;
assign page_ab = lmpr[4:0];
assign rom0_sel = ~lmpr[5] & !addr[15:14];
assign rom1_sel = lmpr[6] & &addr[15:14];
assign ram_wp = lmpr[7] & !addr[15:14];

reg  [7:0] hmpr;
assign page_cd = hmpr[4:0];
wire [1:0] mode3_hi = hmpr[6:5];
assign ext_ram = hmpr[7] &  addr[15];

wire       sid_sel  = (addr[7:0] == 212); // D4
wire       fdd_sel  = &addr[7:5] & ~addr[3]; // 224-231(E0-E7), 240-247(F0-F7)
wire       lptd_sel = (addr[7:0] == 232); // E8
wire       lpts_sel = (addr[7:0] == 233); // E9
//clut, hpen, lpen  = (addr[7:0] == 248); // F8
wire       stat_sel = (addr[7:0] == 249); // F9
wire       lmpr_sel = (addr[7:0] == 250); // FA
wire       hmpr_sel = (addr[7:0] == 251); // FB
//         vmpr_sel = (addr[7:0] == 252); // FC
wire       midi_sel = (addr[7:0] == 253); // FD
assign kbdr_sel = (addr[7:0] == 254); // FE
wire       brdr_sel = (addr[7:0] == 254); // FE
//         attr_sel = (addr[7:0] == 255); // FF

always @(posedge clk_sys) begin
	reg old_we;
	
	if(reset) begin
		lmpr <= 0;
		hmpr <= 0;
		brdr <= 0;
	end else begin
		old_we <= port_we;
		if(port_we & ~old_we) begin
			if(brdr_sel) brdr <= cpu_dout;
			if(lmpr_sel) lmpr <= cpu_dout;
			if(hmpr_sel) hmpr <= cpu_dout;
		end
	end
end

always_comb begin
	casex({kbdr_sel, stat_sel, lmpr_sel, hmpr_sel, vid_sel, fdd_sel, kjoy_sel, lptd_sel | lpts_sel})
		'b1XXXXXXX: asic_dout = {soff, ~tape_in, 1'b0, hid_data};
		'b01XXXXXX: asic_dout = {key_data[7:5], ~INT_midi, ~INT_frame, 2'b11, ~INT_line};
		'b001XXXXX: asic_dout = lmpr;
		'b0001XXXX: asic_dout = hmpr;
		'b00001XXX: asic_dout = vid_dout;
		'b000001XX: asic_dout = fdd1_io ? fdd1_dout : fdd2_dout;
		'b0000001X: asic_dout = {2'b00, joystick_0[5:0] | joystick_1[5:0]};
		'b00000001: asic_dout = 0; // fake LPT port.
		'b00000000: asic_dout = 8'hFF;
	endcase
end

reg        midi_tx;
always @(posedge clk_sys) begin
	reg       old_we;
	reg [8:0] tx_time;
	reg       available;
	
	if(reset) begin
		INT_midi <=0;
		tx_time <= 0;
		midi_tx <= 0;
		available <= 0;
	end else begin
		if(ce_1m) begin
			if(tx_time) begin
				tx_time <= tx_time - 1'd1;
				if(tx_time == 15) INT_midi <= 1;
			end else begin
				{INT_midi, midi_tx} <= 0;
				if(available) begin
					midi_tx   <= 1;
					tx_time   <= 319;
					available <= 0;
				end
			end
		end

		old_we <= port_we;
		if(port_we & ~old_we & midi_sel) available <= 1;
	end
end


////////////////////   AUDIO   ///////////////////
wire [7:0] psg_ch_l;
wire [7:0] psg_ch_r;
assign tape_in = 0; //tape is not implemented (yet?)

saa1099 psg
(
	.clk_sys(clk_sys),
	.ce(ce_psg),
	.rst_n(~reset),
	.cs_n((addr[7:0] != 255) | nIORQ),
	.a0(addr[8]),
	.wr_n(nWR),
	.din(cpu_dout),
	.out_l(psg_ch_l),
	.out_r(psg_ch_r)
);

wire [18:0] aud_l = {1'b0, psg_ch_l, psg_ch_l, 2'd0} + {1'b0, ear_out, mic_out, tape_in, 15'd0} + {vox_l,vox_l,2'd0};
wire [18:0] aud_r = {1'b0, psg_ch_r, psg_ch_r, 2'd0} + {1'b0, ear_out, mic_out, tape_in, 15'd0} + {vox_r,vox_r,2'd0};

// MiSTer saca audio sin signo; M2M lo quiere con signo. Se usa media escala positiva.
assign audio_l_o = {1'b0, aud_l[18:4]};
assign audio_r_o = {1'b0, aud_r[18:4]};


always @(posedge clk_sys) begin
	reg old_we, old_stb;
	reg [7:0] data;

	if(reset) {vox_l, vox_r, old_stb, data} <= 0;
	else begin
		old_we <= port_we;
		if(port_we & ~old_we) begin
			if(lptd_sel) data <= cpu_dout;
			if(lpts_sel) begin
				if(~old_stb & cpu_dout[0]) vox_l <= data;
				if(old_stb & ~cpu_dout[0]) vox_r <= data;
				old_stb <= cpu_dout[0];
			end
		end
	end
end


////////////////////   VIDEO   ///////////////////
assign soff = (brdr[7] & video_mode[1]) | (turbo_boot & ~reset);

sam_video video
(
	.reset(reset),
	.CLK_VIDEO(clk_sys),
	.ce_6mp(ce_6mp),
	.ce_6mn(ce_6mn),
	.ce_24m(ce_24m),

	.addr(addr),
	.din(cpu_dout),
	.dout(vid_dout),
	.dout_en(vid_sel),
	.port_we(port_we),

	.mem_contention(mem_contention),
	.io_contention(io_contention),
	.INT_line(INT_line),
	.INT_frame(INT_frame),

	.vram_addr1(vram_addr1),
	.vram_addr2(vram_addr2),
	.vram_dout1(vram_dout1),
	.vram_dout2(vram_dout2),
	.vram_rd(vram_rd),

	.soff(soff),
	.video_mode(video_mode),
	.mode3_hi(mode3_hi),
	.midi_tx(midi_tx),
	.full_zx(status[12:11] == 1),
	.crop(1'b0),

	.VGA_R(video_r_o),
	.VGA_G(video_g_o),
	.VGA_B(video_b_o),
	.VGA_VS(video_vs_o),
	.VGA_HS(video_hs_o),
	.VGA_HBLANK(video_hblank_o),
	.VGA_VBLANK(video_vblank_o)
);

////////////////////   HID   /////////////////////
assign key_data = key_data_i;

assign kjoy_sel = (addr[7:0] == 'h1F);
assign hid_data = key_data[4:0]
	& (addr[12] ? 5'b11111 : ~{joystick_0[1],  joystick_0[0], joystick_0[2], joystick_0[3], joystick_0[4] | joystick_0[5]})
	& (addr[11] ? 5'b11111 : ~{joystick_1[4] | joystick_1[5], joystick_1[3], joystick_1[2], joystick_1[0],  joystick_1[1]});

///////////////////   FDC   ///////////////////
// Hito 1: sin disquetera. Los puertos responden como si no hubiera unidad.
// El WD1793 del core de MiSTer se integrara en el hito 2 junto con vdrives.vhd.
assign fdd1_io = fdd_sel & ~addr[4] & ~nIORQ & nM1;
wire        fdd2_io   = fdd_sel &  addr[4] & ~nIORQ & nM1;
assign fdd1_dout = 8'hFF;
assign fdd2_dout = 8'hFF;

endmodule
