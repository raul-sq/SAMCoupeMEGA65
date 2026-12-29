----------------------------------------------------------------------------------
-- MiSTer2MEGA65 Framework
--
-- Wrapper for the MiSTer core that runs exclusively in the core's clock domanin
--
-- SAM Coupe para MEGA65: envuelve sam_core (derivado del core de MiSTer de Sorgelig)
--
-- MiSTer2MEGA65 done by sy2002 and MJoergen in 2022 and licensed under GPL v3
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.video_modes_pkg.all;

entity main is
   generic (
      G_VDNUM                 : natural                     -- amount of virtual drives
   );
   port (
      clk_main_i              : in  std_logic;
      reset_soft_i            : in  std_logic;
      reset_hard_i            : in  std_logic;
      pause_i                 : in  std_logic;

      -- MiSTer core main clock speed:
      -- Make sure you pass very exact numbers here, because they are used for avoiding clock drift at derived clocks
      clk_main_speed_i        : in  natural;

      -- Video output
      video_ce_o              : out std_logic;
      video_ce_ovl_o          : out std_logic;
      video_red_o             : out std_logic_vector(7 downto 0);
      video_green_o           : out std_logic_vector(7 downto 0);
      video_blue_o            : out std_logic_vector(7 downto 0);
      video_vs_o              : out std_logic;
      video_hs_o              : out std_logic;
      video_hblank_o          : out std_logic;
      video_vblank_o          : out std_logic;

      -- Audio output (Signed PCM)
      audio_left_o            : out signed(15 downto 0);
      audio_right_o           : out signed(15 downto 0);

      -- M2M Keyboard interface
      kb_key_num_i            : in  integer range 0 to 79;    -- cycles through all MEGA65 keys
      kb_key_pressed_n_i      : in  std_logic;                -- low active: debounced feedback: is kb_key_num_i pressed right now?

      -- Keyboard layout: 0 = symbols, 1 = positions (see keyboard.vhd)
      kb_positional_i         : in  std_logic;

      -- MEGA65 joysticks and paddles/mouse/potentiometers
      joy_1_up_n_i            : in  std_logic;
      joy_1_down_n_i          : in  std_logic;
      joy_1_left_n_i          : in  std_logic;
      joy_1_right_n_i         : in  std_logic;
      joy_1_fire_n_i          : in  std_logic;

      joy_2_up_n_i            : in  std_logic;
      joy_2_down_n_i          : in  std_logic;
      joy_2_left_n_i          : in  std_logic;
      joy_2_right_n_i         : in  std_logic;
      joy_2_fire_n_i          : in  std_logic;

      pot1_x_i                : in  std_logic_vector(7 downto 0);
      pot1_y_i                : in  std_logic_vector(7 downto 0);
      pot2_x_i                : in  std_logic_vector(7 downto 0);
      pot2_y_i                : in  std_logic_vector(7 downto 0)
   );
end entity main;

architecture synthesis of main is

   -- El nucleo del SAM Coupe esta en SystemVerilog (CORE/samcoupe/sam_core.sv)
   component sam_core is
      port (
         clk_sys        : in  std_logic;
         reset_i        : in  std_logic;
         cpu_speed_i    : in  std_logic_vector(2 downto 0);
         zx_speed_i     : in  std_logic_vector(1 downto 0);
         ce_pix_o       : out std_logic;
         ce_pix2x_o     : out std_logic;
         video_r_o      : out std_logic_vector(7 downto 0);
         video_g_o      : out std_logic_vector(7 downto 0);
         video_b_o      : out std_logic_vector(7 downto 0);
         video_hs_o     : out std_logic;
         video_vs_o     : out std_logic;
         video_hblank_o : out std_logic;
         video_vblank_o : out std_logic;
         audio_l_o      : out std_logic_vector(15 downto 0);
         audio_r_o      : out std_logic_vector(15 downto 0);
         kbd_row_o      : out std_logic_vector(7 downto 0);
         key_data_i     : in  std_logic_vector(7 downto 0);
         nmi_i          : in  std_logic;
         joystick_0     : in  std_logic_vector(5 downto 0);
         joystick_1     : in  std_logic_vector(5 downto 0)
      );
   end component;

   signal reset            : std_logic;
   signal kbd_row          : std_logic_vector(7 downto 0);
   signal key_data         : std_logic_vector(7 downto 0);
   signal nmi              : std_logic;
   signal audio_l          : std_logic_vector(15 downto 0);
   signal audio_r          : std_logic_vector(15 downto 0);
   signal joy_0            : std_logic_vector(5 downto 0);
   signal joy_1            : std_logic_vector(5 downto 0);

begin

   -- Pulsacion corta o larga del boton de reset: ambas reinician el SAM
   reset <= reset_soft_i or reset_hard_i;

   -- Formato de joystick de MiSTer: 0=derecha 1=izquierda 2=abajo 3=arriba 4=fuego 5=fuego 2
   joy_0 <= '0' & not joy_1_fire_n_i & not joy_1_up_n_i & not joy_1_down_n_i & not joy_1_left_n_i & not joy_1_right_n_i;
   joy_1 <= '0' & not joy_2_fire_n_i & not joy_2_up_n_i & not joy_2_down_n_i & not joy_2_left_n_i & not joy_2_right_n_i;

   i_sam_core : sam_core
      port map (
         clk_sys        => clk_main_i,
         reset_i        => reset,

         cpu_speed_i    => "000",         -- velocidad original
         zx_speed_i     => "00",          -- modo ZX emulado

         -- 15 kHz PAL: 12 MHz de pixel antes del scandoubler y 24 MHz despues
         ce_pix_o       => video_ce_o,
         ce_pix2x_o     => video_ce_ovl_o,
         video_r_o      => video_red_o,
         video_g_o      => video_green_o,
         video_b_o      => video_blue_o,
         video_hs_o     => video_hs_o,
         video_vs_o     => video_vs_o,
         video_hblank_o => video_hblank_o,
         video_vblank_o => video_vblank_o,

         audio_l_o      => audio_l,
         audio_r_o      => audio_r,

         kbd_row_o      => kbd_row,
         key_data_i     => key_data,
         nmi_i          => nmi,

         joystick_0     => joy_0,
         joystick_1     => joy_1
      ); -- i_sam_core

   audio_left_o  <= signed(audio_l);
   audio_right_o <= signed(audio_r);

   i_keyboard : entity work.keyboard
      port map (
         clk_main_i           => clk_main_i,

         -- Interface to the MEGA65 keyboard
         key_num_i            => kb_key_num_i,
         key_pressed_n_i      => kb_key_pressed_n_i,

         positional_i         => kb_positional_i,

         -- SAM Coupe matrix
         row_sel_i            => kbd_row,
         key_data_o           => key_data,
         nmi_o                => nmi
      ); -- i_keyboard

end architecture synthesis;
