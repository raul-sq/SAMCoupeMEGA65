`timescale 1ns/1ps
module tb(input clk, input reset, input [7:0] key_data, input nmi,
  output ce_pix, output [7:0] r, g, b, output hs, vs, hbl, vbl,
  output [15:0] al, ar, output [7:0] kbd_row);
  wire ce2;
  sam_core core(.clk_sys(clk), .reset_i(reset), .cpu_speed_i(3'd0), .zx_speed_i(2'd0),
    .ce_pix_o(ce_pix), .ce_pix2x_o(ce2), .video_r_o(r), .video_g_o(g), .video_b_o(b),
    .video_hs_o(hs), .video_vs_o(vs), .video_hblank_o(hbl), .video_vblank_o(vbl),
    .audio_l_o(al), .audio_r_o(ar), .kbd_row_o(kbd_row), .key_data_i(key_data), .nmi_i(nmi),
    .joystick_0(6'd0), .joystick_1(6'd0));
endmodule
