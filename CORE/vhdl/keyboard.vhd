----------------------------------------------------------------------------------
-- SAM Coupe for MEGA65
--
-- Keyboard: converts the MEGA65 keys to the SAM Coupe keyboard matrix
--
-- The SAM matrix has 9 rows of 8 bits, low active. Rows 0 to 7 are selected by a 0
-- in the address bus bits 15..8. Row 8 is always there, unless all eight bits are 1.
--
--   row 0: SHIFT  Z  X  C  V  F1  F2  F3
--   row 1: A  S  D  F  G  F4  F5  F6
--   row 2: Q  W  E  R  T  F7  F8  F9
--   row 3: 1  2  3  4  5  ESC  TAB  CAPS
--   row 4: 0  9  8  7  6  -  +  DELETE
--   row 5: P  O  I  U  Y  =  "  F0
--   row 6: RETURN  L  K  J  H  ;  :  EDIT
--   row 7: SPACE  SYMBOL  M  N  B  ,  .  INV
--   row 8: CNTRL  UP  DOWN  LEFT  RIGHT
--
-- There are two layouts:
--
-- 1. Symbols (positional_i = '0'): each key types the character that the MEGA65
--    itself types with it. Most keys are the same on both machines and go straight
--    into the matrix. The others need a different SAM key, often with a different
--    SHIFT or SYMBOL than the one that the user holds down. The function "translate"
--    lists them. They are played by a small state machine, because the SAM ROM reads
--    the matrix row by row: the modifiers have to be stable before the key goes down
--    and until after it goes up, otherwise the ROM could see a wrong combination.
--
-- 2. Positions (positional_i = '1'): fixed one to one mapping, for software that
--    reads the matrix directly.
--
-- Based on the MiSTer2MEGA65 template by sy2002 and MJoergen (2022). GPL v3.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity keyboard is
   generic (
      G_GUARD_CYC          : natural := 288_000;         -- 3 ms at 96 MHz: modifiers stable before and after the key
      G_HOLD_CYC           : natural := 4_320_000        -- 45 ms at 96 MHz: shortest key press, more than two frames
   );
   port (
      clk_main_i           : in std_logic;               -- core clock

      -- Interface to the MEGA65 keyboard
      key_num_i            : in integer range 0 to 79;   -- cycles through all MEGA65 keys
      key_pressed_n_i      : in std_logic;               -- low active: debounced feedback: is kb_key_num_i pressed right now?

      positional_i         : in std_logic;               -- 0 = symbols, 1 = positions

      -- SAM Coupe matrix
      row_sel_i            : in  std_logic_vector(7 downto 0);   -- address bus bits 15..8
      key_data_o           : out std_logic_vector(7 downto 0);   -- low active
      nmi_o                : out std_logic                       -- NMI button (RESTORE key)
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
signal m     : matrix_t := (others => (others => '1'));                              -- what the SAM sees
signal m_pos : matrix_t;                              -- layout "positions"
signal m_sym : matrix_t;                              -- layout "symbols"

-- A SAM key together with the modifiers that it needs
type sam_key_t is record
   valid  : boolean;                                  -- false: the key goes straight into the matrix (or does nothing)
   row    : integer range 0 to 7;
   col    : integer range 0 to 7;
   shift  : std_logic;
   symbol : std_logic;
end record;

constant C_NO_KEY : sam_key_t := (false, 0, 0, '0', '0');

-- Keys that need translation in the layout "symbols"
pure function translate(key : integer; shift : std_logic; mega : std_logic) return sam_key_t is
   variable alt : std_logic;
begin
   alt := shift or mega;
   case key is
      -- same character with and without modifiers
      when m65_at         => return (true, 3, 1, '1', '0');                            -- @ = SHIFT 2
      when m65_asterisk   => return (true, 4, 6, '1', '0');                            -- * = SHIFT +
      when m65_gbp        => return (true, 6, 1, '0', '1');                            -- pound = SYMBOL L
      when m65_arrow_up   => return (true, 6, 4, '0', '1');                            -- ^ = SYMBOL H
      when m65_arrow_left => return (true, 5, 5, '1', '0');                            -- _ = SHIFT =
      when m65_clr_home   => return (true, 7, 7, '0', '0');                            -- INV

      when m65_slash =>
         if    mega  = '1' then return (true, 7, 7, '1', '0');                         -- \ = SHIFT INV
         elsif shift = '1' then return (true, 0, 2, '0', '1');                         -- ? = SYMBOL X
         else                   return (true, 4, 5, '1', '0'); end if;                 -- / = SHIFT -

      when m65_colon =>
         if    mega  = '1' then return (true, 1, 3, '0', '1');                         -- { = SYMBOL F
         elsif shift = '1' then return (true, 2, 3, '0', '1'); end if;                 -- [ = SYMBOL R

      when m65_semicolon =>
         if    mega  = '1' then return (true, 1, 4, '0', '1');                         -- } = SYMBOL G
         elsif shift = '1' then return (true, 2, 4, '0', '1'); end if;                 -- ] = SYMBOL T

      when m65_comma =>
         if    mega  = '1' then return (true, 4, 0, '1', '0');                         -- ~ = SHIFT 0
         elsif shift = '1' then return (true, 2, 0, '0', '1'); end if;                 -- < = SYMBOL Q

      when m65_dot =>
         if    mega  = '1' then return (true, 4, 1, '0', '1');                         -- | = SYMBOL 9
         elsif shift = '1' then return (true, 2, 1, '0', '1'); end if;                 -- > = SYMBOL W

      when m65_2 =>
         if shift = '1' and mega = '0' then return (true, 5, 6, '0', '0'); end if;     -- "

      when m65_0 =>
         if shift = '1' and mega = '0' then return (true, 1, 3, '0', '1'); end if;     -- { = SYMBOL F

      -- function keys: the even ones with SHIFT (or MEGA), as printed on the keys
      when m65_f1 => if alt = '1' then return (true, 0, 6, '0', '0'); else return (true, 0, 5, '0', '0'); end if;  -- F2, F1
      when m65_f3 => if alt = '1' then return (true, 1, 5, '0', '0'); else return (true, 0, 7, '0', '0'); end if;  -- F4, F3
      when m65_f5 => if alt = '1' then return (true, 1, 7, '0', '0'); else return (true, 1, 6, '0', '0'); end if;  -- F6, F5
      when m65_f7 => if alt = '1' then return (true, 2, 6, '0', '0'); else return (true, 2, 5, '0', '0'); end if;  -- F8, F7
      when m65_f9 => if alt = '1' then return (true, 5, 7, '0', '0'); else return (true, 2, 7, '0', '0'); end if;  -- F0, F9

      when others => null;
   end case;
   return C_NO_KEY;
end function translate;

pure function is_modifier(key : integer) return boolean is
begin
   return key = m65_left_shift or key = m65_right_shift or key = m65_mega or key = m65_ctrl;
end function is_modifier;

type state_t is (IDLE_ST, SETUP_ST, HOLD_ST, RELEASE_ST);
signal state       : state_t := IDLE_ST;
signal timer       : natural range 0 to G_HOLD_CYC := 0;
signal cur         : sam_key_t := C_NO_KEY;           -- translated key being played
signal cur_num     : integer range 0 to 79 := 0;      -- MEGA65 key that it comes from
signal nxt         : sam_key_t := C_NO_KEY;           -- translated key that is waiting
signal nxt_num     : integer range 0 to 79 := 0;
signal hurry       : std_logic := '0';                -- another key went down: finish the current one

signal translated  : std_logic_vector(79 downto 0) := (others => '0');  -- pressed as translated key: keep it out of the matrix
signal muted       : std_logic_vector(79 downto 0) := (others => '0');  -- pressed while a translated key was played: wait

begin

   sample : process(clk_main_i)
      variable shift_v : std_logic;
      variable mega_v  : std_logic;
      variable t_v     : sam_key_t;
   begin
      if rising_edge(clk_main_i) then

         key_pressed_n(key_num_i) <= key_pressed_n_i;

         -- Play the translated key
         if timer /= 0 then
            timer <= timer - 1;
         end if;

         case state is
            when IDLE_ST =>
               hurry <= '0';
               if not nxt.valid then
                  muted     <= (others => '0');
               else
                  cur       <= nxt;
                  cur_num   <= nxt_num;
                  nxt.valid <= false;
                  timer     <= G_GUARD_CYC;
                  state     <= SETUP_ST;
               end if;

            when SETUP_ST =>                          -- modifiers only
               if timer = 0 then
                  timer <= G_HOLD_CYC;
                  state <= HOLD_ST;
               end if;

            when HOLD_ST =>                           -- modifiers and key
               if timer = 0 and (key_pressed_n(cur_num) = '1' or hurry = '1') then
                  timer <= G_GUARD_CYC;
                  state <= RELEASE_ST;
               end if;

            when RELEASE_ST =>                        -- modifiers only
               if timer = 0 then
                  state <= IDLE_ST;
               end if;
         end case;

         -- A key went down
         if key_pressed_n_i = '0' and key_pressed_n(key_num_i) = '1' then
            shift_v := not (key_pressed_n(m65_left_shift) and key_pressed_n(m65_right_shift));
            mega_v  := not key_pressed_n(m65_mega);
            t_v     := translate(key_num_i, shift_v, mega_v);
            if t_v.valid and positional_i = '0' then
               nxt                   <= t_v;
               nxt_num               <= key_num_i;
               translated(key_num_i) <= '1';
               hurry                 <= '1';
            elsif state /= IDLE_ST and not is_modifier(key_num_i) then
               muted(key_num_i)      <= '1';
               hurry                 <= '1';
            end if;
         end if;

         -- A key went up
         if key_pressed_n_i = '1' then
            translated(key_num_i) <= '0';
            muted(key_num_i)      <= '0';
         end if;
      end if;
   end process sample;

   ---------------------------------------------------------------------------------
   -- Layout "positions"
   ---------------------------------------------------------------------------------

   -- row 0
   m_pos(0)(0) <= key_pressed_n(m65_left_shift) and key_pressed_n(m65_right_shift);  -- SHIFT
   m_pos(0)(1) <= key_pressed_n(m65_z);
   m_pos(0)(2) <= key_pressed_n(m65_x);
   m_pos(0)(3) <= key_pressed_n(m65_c);
   m_pos(0)(4) <= key_pressed_n(m65_v);
   m_pos(0)(5) <= key_pressed_n(m65_f1);                                             -- F1
   m_pos(0)(6) <= key_pressed_n(m65_f3);                                             -- F2
   m_pos(0)(7) <= key_pressed_n(m65_f5);                                             -- F3

   -- row 1
   m_pos(1)(0) <= key_pressed_n(m65_a);
   m_pos(1)(1) <= key_pressed_n(m65_s);
   m_pos(1)(2) <= key_pressed_n(m65_d);
   m_pos(1)(3) <= key_pressed_n(m65_f);
   m_pos(1)(4) <= key_pressed_n(m65_g);
   m_pos(1)(5) <= key_pressed_n(m65_f7);                                             -- F4
   m_pos(1)(6) <= key_pressed_n(m65_f9);                                             -- F5
   m_pos(1)(7) <= key_pressed_n(m65_f11);                                            -- F6

   -- row 2
   m_pos(2)(0) <= key_pressed_n(m65_q);
   m_pos(2)(1) <= key_pressed_n(m65_w);
   m_pos(2)(2) <= key_pressed_n(m65_e);
   m_pos(2)(3) <= key_pressed_n(m65_r);
   m_pos(2)(4) <= key_pressed_n(m65_t);
   m_pos(2)(5) <= key_pressed_n(m65_f13);                                            -- F7
   m_pos(2)(6) <= key_pressed_n(m65_gbp);                                            -- F8
   m_pos(2)(7) <= key_pressed_n(m65_clr_home);                                       -- F9 (BOOT)

   -- row 3
   m_pos(3)(0) <= key_pressed_n(m65_1);
   m_pos(3)(1) <= key_pressed_n(m65_2);
   m_pos(3)(2) <= key_pressed_n(m65_3);
   m_pos(3)(3) <= key_pressed_n(m65_4);
   m_pos(3)(4) <= key_pressed_n(m65_5);
   m_pos(3)(5) <= key_pressed_n(m65_esc) and key_pressed_n(m65_run_stop);            -- ESC
   m_pos(3)(6) <= key_pressed_n(m65_tab);                                            -- TAB
   m_pos(3)(7) <= key_pressed_n(m65_capslock);                                       -- CAPS

   -- row 4
   m_pos(4)(0) <= key_pressed_n(m65_0);
   m_pos(4)(1) <= key_pressed_n(m65_9);
   m_pos(4)(2) <= key_pressed_n(m65_8);
   m_pos(4)(3) <= key_pressed_n(m65_7);
   m_pos(4)(4) <= key_pressed_n(m65_6);
   m_pos(4)(5) <= key_pressed_n(m65_minus);                                          -- -
   m_pos(4)(6) <= key_pressed_n(m65_plus);                                           -- +
   m_pos(4)(7) <= key_pressed_n(m65_ins_del);                                        -- DELETE

   -- row 5
   m_pos(5)(0) <= key_pressed_n(m65_p);
   m_pos(5)(1) <= key_pressed_n(m65_o);
   m_pos(5)(2) <= key_pressed_n(m65_i);
   m_pos(5)(3) <= key_pressed_n(m65_u);
   m_pos(5)(4) <= key_pressed_n(m65_y);
   m_pos(5)(5) <= key_pressed_n(m65_equal);                                          -- =
   m_pos(5)(6) <= key_pressed_n(m65_at);                                             -- "
   m_pos(5)(7) <= key_pressed_n(m65_asterisk);                                       -- F0

   -- row 6
   m_pos(6)(0) <= key_pressed_n(m65_return);
   m_pos(6)(1) <= key_pressed_n(m65_l);
   m_pos(6)(2) <= key_pressed_n(m65_k);
   m_pos(6)(3) <= key_pressed_n(m65_j);
   m_pos(6)(4) <= key_pressed_n(m65_h);
   m_pos(6)(5) <= key_pressed_n(m65_semicolon);                                      -- ;
   m_pos(6)(6) <= key_pressed_n(m65_colon);                                          -- :
   m_pos(6)(7) <= key_pressed_n(m65_alt);                                            -- EDIT

   -- row 7
   m_pos(7)(0) <= key_pressed_n(m65_space);
   m_pos(7)(1) <= key_pressed_n(m65_mega);                                           -- SYMBOL
   m_pos(7)(2) <= key_pressed_n(m65_m);
   m_pos(7)(3) <= key_pressed_n(m65_n);
   m_pos(7)(4) <= key_pressed_n(m65_b);
   m_pos(7)(5) <= key_pressed_n(m65_comma);                                          -- ,
   m_pos(7)(6) <= key_pressed_n(m65_dot);                                            -- .
   m_pos(7)(7) <= key_pressed_n(m65_slash);                                          -- INV

   -- row 8
   m_pos(8)(0) <= key_pressed_n(m65_ctrl);                                           -- CNTRL
   m_pos(8)(1) <= key_pressed_n(m65_up_crsr);
   m_pos(8)(2) <= key_pressed_n(m65_vert_crsr);
   m_pos(8)(3) <= key_pressed_n(m65_left_crsr);
   m_pos(8)(4) <= key_pressed_n(m65_horz_crsr);
   m_pos(8)(7 downto 5) <= "111";

   ---------------------------------------------------------------------------------
   -- Layout "symbols": keys that go straight into the matrix, plus the translated key
   ---------------------------------------------------------------------------------

   symbols : process(all)
      variable k : std_logic_vector(79 downto 0);     -- low active
      variable v : matrix_t;
   begin
      k := key_pressed_n or translated or muted;

      v(0) := "111" & k(m65_v) & k(m65_c) & k(m65_x) & k(m65_z) & (k(m65_left_shift) and k(m65_right_shift));
      v(1) := "111" & k(m65_g) & k(m65_f) & k(m65_d) & k(m65_s) & k(m65_a);
      v(2) := "111" & k(m65_t) & k(m65_r) & k(m65_e) & k(m65_w) & k(m65_q);
      v(3) := k(m65_capslock) & k(m65_tab) & (k(m65_esc) and k(m65_run_stop)) & k(m65_5) & k(m65_4) & k(m65_3) & k(m65_2) & k(m65_1);
      v(4) := k(m65_ins_del) & k(m65_plus) & k(m65_minus) & k(m65_6) & k(m65_7) & k(m65_8) & k(m65_9) & k(m65_0);
      v(5) := "11" & k(m65_equal) & k(m65_y) & k(m65_u) & k(m65_i) & k(m65_o) & k(m65_p);
      v(6) := k(m65_alt) & k(m65_colon) & k(m65_semicolon) & k(m65_h) & k(m65_j) & k(m65_k) & k(m65_l) & k(m65_return);
      v(7) := '1' & k(m65_dot) & k(m65_comma) & k(m65_b) & k(m65_n) & k(m65_m) & k(m65_mega) & k(m65_space);
      v(8) := "111" & k(m65_horz_crsr) & k(m65_left_crsr) & k(m65_vert_crsr) & k(m65_up_crsr) & k(m65_ctrl);

      if state /= IDLE_ST then
         v(0)(0) := not cur.shift;
         v(7)(1) := not cur.symbol;
         if state = HOLD_ST then
            v(cur.row)(cur.col) := '0';
         end if;
      end if;
      m_sym <= v;
   end process symbols;

   -- Registered, to keep the paths into the core short
   layout : process(clk_main_i)
   begin
      if rising_edge(clk_main_i) then
         if positional_i = '1' then
            m <= m_pos;
         else
            m <= m_sym;
         end if;
      end if;
   end process layout;

   -- Matrix read-out, same as in keyboard.sv of the MiSTer core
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
