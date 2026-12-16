//============================================================================
//
//  SAM Coupe para MEGA65: 512 KB de RAM en block RAM
//
//  Sustituye a rtl/sdram.sv del core de MiSTer (Sorgelig) manteniendo su
//  interfaz logica: un puerto de CPU de 8 bits y dos lecturas de video de
//  16 bits que se piden conmutando vid_rd.
//
//  Convenio de las lecturas de video (identico al de sdram.sv):
//     vid_dataN[7:0]  = byte en vid_addrN
//     vid_dataN[15:8] = byte en (vid_addrN xor 1)
//
//  La memoria se guarda como dos bancos de 256K x 8 (bytes pares e impares)
//  para que Vivado infiera block RAM de doble puerto sin byte-enables.
//
//  Puerto A: CPU (lectura y escritura). Puerto B: video (solo lectura),
//  multiplexado en el tiempo entre vid_addr1 y vid_addr2.
//
//  2026, port a MEGA65 con MiSTer2MEGA65. Licencia GPL v2 o posterior.
//
//============================================================================

// Otros ficheros del proyecto dejan activo `default_nettype none; aqui se restablece.
`default_nettype wire

module sam_ram
(
	input             clk,

	// CPU
	input      [18:0] addr,
	input       [7:0] din,
	output      [7:0] dout,
	input             we,

	// Video
	input      [18:0] vid_addr1,
	input      [18:0] vid_addr2,
	output reg [15:0] vid_data1,
	output reg [15:0] vid_data2,
	input             vid_rd       // cada cambio de nivel pide las dos lecturas
);

(* ram_style = "block" *) reg [7:0] ram_even[0:262143];
(* ram_style = "block" *) reg [7:0] ram_odd [0:262143];

// ---------------------------------------------------------------- Puerto A
reg [7:0] qa_even, qa_odd;
reg       a0_r;

always @(posedge clk) begin
	if(we & ~addr[0]) ram_even[addr[18:1]] <= din;
	qa_even <= ram_even[addr[18:1]];
end

always @(posedge clk) begin
	if(we &  addr[0]) ram_odd[addr[18:1]] <= din;
	qa_odd <= ram_odd[addr[18:1]];
end

always @(posedge clk) a0_r <= addr[0];

assign dout = a0_r ? qa_odd : qa_even;

// ---------------------------------------------------------------- Puerto B
reg [17:0] b_addr;
reg  [7:0] qb_even, qb_odd;

always @(posedge clk) qb_even <= ram_even[b_addr];
always @(posedge clk) qb_odd  <= ram_odd [b_addr];

// Secuencia tras un cambio de vid_rd:
//   ciclo 0: se presenta vid_addr1
//   ciclo 1: se presenta vid_addr2
//   ciclo 2: llega el dato 1
//   ciclo 3: llega el dato 2
reg       vid_rd_r = 0;
reg [2:0] step = 0;
reg       sel1, sel2;

wire [15:0] qb_word1 = sel1 ? {qb_even, qb_odd} : {qb_odd, qb_even};
wire [15:0] qb_word2 = sel2 ? {qb_even, qb_odd} : {qb_odd, qb_even};

always @(posedge clk) begin
	case(step)
		0: if(vid_rd_r != vid_rd) begin
				vid_rd_r <= vid_rd;
				b_addr   <= vid_addr1[18:1];
				sel1     <= vid_addr1[0];
				step     <= 1;
			end
		1: begin
				b_addr   <= vid_addr2[18:1];
				sel2     <= vid_addr2[0];
				step     <= 2;
			end
		2: begin
				vid_data1 <= qb_word1;
				step      <= 3;
			end
		3: begin
				vid_data2 <= qb_word2;
				step      <= 0;
			end
		default: step <= 0;
	endcase
end

endmodule
