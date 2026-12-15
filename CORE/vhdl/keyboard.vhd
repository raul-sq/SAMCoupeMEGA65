----------------------------------------------------------------------------------
-- SAM Coupe para MEGA65
--
-- Teclado: convierte las teclas del MEGA65 en la matriz del SAM Coupe.
--
-- La matriz del SAM tiene 9 filas de 8 bits, activas a nivel bajo. Las filas 0 a 7
-- se seleccionan con un 0 en los bits 15..8 del bus de direcciones; la fila 8 esta
-- siempre presente y solo se enmascara cuando los ocho bits altos valen 1.
--
--   fila 0: SHIFT  Z  X  C  V  F1  F2  F3
--   fila 1: A  S  D  F  G  F4  F5  F6
--   fila 2: Q  W  E  R  T  F7  F8  F9
--   fila 3: 1  2  3  4  5  ESC  TAB  CAPS
--   fila 4: 0  9  8  7  6  -  +  DELETE
--   fila 5: P  O  I  U  Y  =  "  F0
--   fila 6: RETURN  L  K  J  H  ;  :  EDIT
--   fila 7: SPACE  SYMBOL  M  N  B  ,  .  INV
--   fila 8: CNTRL  ARRIBA  ABAJO  IZQUIERDA  DERECHA
--
-- El mapa es posicional y provisional (hito 1).
--
-- Basado en la plantilla de MiSTer2MEGA65 (sy2002 y MJoergen, 2022). GPL v3.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity keyboard is
   port (
      clk_main_i           : in std_logic;               -- core clock

      -- Interface to the MEGA65 keyboard
      key_num_i            : in integer range 0 to 79;   -- cycles through all MEGA65 keys
      key_pressed_n_i      : in std_logic;               -- low active: debounced feedback: is kb_key_num_i pressed right now?

      -- Matriz del SAM Coupe
      row_sel_i            : in  std_logic_vector(7 downto 0);   -- bits 15..8 del bus de direcciones
      key_data_o           : out std_logic_vector(7 downto 0);   -- activo a nivel bajo
      nmi_o                : out std_logic                       -- boton NMI (tecla RESTORE)
   );
end keyboard;

architecture beh of keyboard is

-- MEGA65 key codes that kb_key_num_i is using while
-- kb_key_pressed_n_i is signalling (low active) which key is pressed
constant m65_ins_del       : integer := 0;
constant m65_return        : integer := 1;
constant m65_horz_crsr     : integer := 2;   -- means cursor right in C64 terminology
constant m65_f7            : integer := 3;
constant m65_f1            : integer := 4;
constant m65_f3            : integer := 5;
constant m65_f5            : integer := 6;
constant m65_vert_crsr     : integer := 7;   -- means cursor down in C64 terminology
constant m65_3             : integer := 8;
constant m65_w             : integer := 9;
constant m65_a             : integer := 10;
constant m65_4             : integer := 11;
constant m65_z             : integer := 12;
constant m65_s             : integer := 13;
constant m65_e             : integer := 14;
constant m65_left_shift    : integer := 15;
constant m65_5             : integer := 16;
constant m65_r             : integer := 17;
constant m65_d             : integer := 18;
constant m65_6             : integer := 19;
constant m65_c             : integer := 20;
constant m65_f             : integer := 21;
constant m65_t             : integer := 22;
constant m65_x             : integer := 23;
constant m65_7             : integer := 24;
constant m65_y             : integer := 25;
constant m65_g             : integer := 26;
constant m65_8             : integer := 27;
constant m65_b             : integer := 28;
constant m65_h             : integer := 29;
constant m65_u             : integer := 30;
constant m65_v             : integer := 31;
constant m65_9             : integer := 32;
constant m65_i             : integer := 33;
constant m65_j             : integer := 34;
constant m65_0             : integer := 35;
constant m65_m             : integer := 36;
constant m65_k             : integer := 37;
constant m65_o             : integer := 38;
constant m65_n             : integer := 39;
constant m65_plus          : integer := 40;
constant m65_p             : integer := 41; 
constant m65_l             : integer := 42;
constant m65_minus         : integer := 43;
constant m65_dot           : integer := 44;
constant m65_colon         : integer := 45;
constant m65_at            : integer := 46;
constant m65_comma         : integer := 47;
constant m65_gbp           : integer := 48;
constant m65_asterisk      : integer := 49;
constant m65_semicolon     : integer := 50;
constant m65_clr_home      : integer := 51;
constant m65_right_shift   : integer := 52;
constant m65_equal         : integer := 53;
constant m65_arrow_up      : integer := 54;  -- symbol, not cursor
constant m65_slash         : integer := 55;
constant m65_1             : integer := 56;
constant m65_arrow_left    : integer := 57;  -- symbol, not cursor
constant m65_ctrl          : integer := 58;
constant m65_2             : integer := 59;
constant m65_space         : integer := 60;
constant m65_mega          : integer := 61;
constant m65_q             : integer := 62;
constant m65_run_stop      : integer := 63;
constant m65_no_scrl       : integer := 64;
constant m65_tab           : integer := 65;
constant m65_alt           : integer := 66;
constant m65_help          : integer := 67;
constant m65_f9            : integer := 68;
constant m65_f11           : integer := 69;
constant m65_f13           : integer := 70;
constant m65_esc           : integer := 71;
constant m65_capslock      : integer := 72;
constant m65_up_crsr       : integer := 73;  -- cursor up
constant m65_left_crsr     : integer := 74;  -- cursor left
constant m65_restore       : integer := 75;

signal key_pressed_n : std_logic_vector(79 downto 0) := (others => '1');

type matrix_t is array (0 to 8) of std_logic_vector(7 downto 0);
signal m : matrix_t;

begin

   keyboard_state : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         key_pressed_n(key_num_i) <= key_pressed_n_i;
      end if;
   end process;

   -- fila 0
   m(0)(0) <= key_pressed_n(m65_left_shift) and key_pressed_n(m65_right_shift);  -- SHIFT
   m(0)(1) <= key_pressed_n(m65_z);
   m(0)(2) <= key_pressed_n(m65_x);
   m(0)(3) <= key_pressed_n(m65_c);
   m(0)(4) <= key_pressed_n(m65_v);
   m(0)(5) <= key_pressed_n(m65_f1);                                             -- F1
   m(0)(6) <= key_pressed_n(m65_f3);                                             -- F2
   m(0)(7) <= key_pressed_n(m65_f5);                                             -- F3

   -- fila 1
   m(1)(0) <= key_pressed_n(m65_a);
   m(1)(1) <= key_pressed_n(m65_s);
   m(1)(2) <= key_pressed_n(m65_d);
   m(1)(3) <= key_pressed_n(m65_f);
   m(1)(4) <= key_pressed_n(m65_g);
   m(1)(5) <= key_pressed_n(m65_f7);                                             -- F4
   m(1)(6) <= key_pressed_n(m65_f9);                                             -- F5
   m(1)(7) <= key_pressed_n(m65_f11);                                            -- F6

   -- fila 2
   m(2)(0) <= key_pressed_n(m65_q);
   m(2)(1) <= key_pressed_n(m65_w);
   m(2)(2) <= key_pressed_n(m65_e);
   m(2)(3) <= key_pressed_n(m65_r);
   m(2)(4) <= key_pressed_n(m65_t);
   m(2)(5) <= key_pressed_n(m65_f13);                                            -- F7
   m(2)(6) <= key_pressed_n(m65_gbp);                                            -- F8
   m(2)(7) <= key_pressed_n(m65_clr_home);                                       -- F9 (BOOT)

   -- fila 3
   m(3)(0) <= key_pressed_n(m65_1);
   m(3)(1) <= key_pressed_n(m65_2);
   m(3)(2) <= key_pressed_n(m65_3);
   m(3)(3) <= key_pressed_n(m65_4);
   m(3)(4) <= key_pressed_n(m65_5);
   m(3)(5) <= key_pressed_n(m65_esc) and key_pressed_n(m65_run_stop);            -- ESC
   m(3)(6) <= key_pressed_n(m65_tab);                                            -- TAB
   m(3)(7) <= key_pressed_n(m65_capslock);                                       -- CAPS

   -- fila 4
   m(4)(0) <= key_pressed_n(m65_0);
   m(4)(1) <= key_pressed_n(m65_9);
   m(4)(2) <= key_pressed_n(m65_8);
   m(4)(3) <= key_pressed_n(m65_7);
   m(4)(4) <= key_pressed_n(m65_6);
   m(4)(5) <= key_pressed_n(m65_minus);                                          -- -
   m(4)(6) <= key_pressed_n(m65_plus);                                           -- +
   m(4)(7) <= key_pressed_n(m65_ins_del);                                        -- DELETE

   -- fila 5
   m(5)(0) <= key_pressed_n(m65_p);
   m(5)(1) <= key_pressed_n(m65_o);
   m(5)(2) <= key_pressed_n(m65_i);
   m(5)(3) <= key_pressed_n(m65_u);
   m(5)(4) <= key_pressed_n(m65_y);
   m(5)(5) <= key_pressed_n(m65_equal);                                          -- =
   m(5)(6) <= key_pressed_n(m65_at);                                             -- "
   m(5)(7) <= key_pressed_n(m65_asterisk);                                       -- F0

   -- fila 6
   m(6)(0) <= key_pressed_n(m65_return);
   m(6)(1) <= key_pressed_n(m65_l);
   m(6)(2) <= key_pressed_n(m65_k);
   m(6)(3) <= key_pressed_n(m65_j);
   m(6)(4) <= key_pressed_n(m65_h);
   m(6)(5) <= key_pressed_n(m65_semicolon);                                      -- ;
   m(6)(6) <= key_pressed_n(m65_colon);                                          -- :
   m(6)(7) <= key_pressed_n(m65_alt);                                            -- EDIT

   -- fila 7
   m(7)(0) <= key_pressed_n(m65_space);
   m(7)(1) <= key_pressed_n(m65_mega);                                           -- SYMBOL
   m(7)(2) <= key_pressed_n(m65_m);
   m(7)(3) <= key_pressed_n(m65_n);
   m(7)(4) <= key_pressed_n(m65_b);
   m(7)(5) <= key_pressed_n(m65_comma);                                          -- ,
   m(7)(6) <= key_pressed_n(m65_dot);                                            -- .
   m(7)(7) <= key_pressed_n(m65_slash);                                          -- INV

   -- fila 8
   m(8)(0) <= key_pressed_n(m65_ctrl);                                           -- CNTRL
   m(8)(1) <= key_pressed_n(m65_up_crsr);
   m(8)(2) <= key_pressed_n(m65_vert_crsr);
   m(8)(3) <= key_pressed_n(m65_left_crsr);
   m(8)(4) <= key_pressed_n(m65_horz_crsr);
   m(8)(7 downto 5) <= "111";

   -- Lectura de la matriz, igual que en keyboard.sv del core de MiSTer
   read_matrix : process(all)
      variable d : std_logic_vector(7 downto 0);
   begin
      d := (others => '1');
      for r in 0 to 7 loop
         if row_sel_i(r) = '0' then
            d := d and m(r);
         end if;
      end loop;
      if row_sel_i /= x"FF" then
         d := d and m(8);
      end if;
      key_data_o <= d;
   end process;

   nmi_o <= not key_pressed_n(m65_restore);

end beh;
