-- Test bench of CORE/vhdl/keyboard.vhd
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
entity tb_kbd is end;
architecture t of tb_kbd is
  signal clk : std_logic := '0'; signal num : integer range 0 to 79 := 0; signal pn : std_logic := '1';
  signal row, d : std_logic_vector(7 downto 0) := x"FF"; signal nmi, positional : std_logic := '0';
  signal pressed : std_logic_vector(79 downto 0) := (others => '0');
  signal glitch_armed : boolean := false;
begin
  clk <= not clk after 5 ns;
  pn <= not pressed(num);
  process(clk) begin if rising_edge(clk) then if num = 79 then num <= 0; else num <= num + 1; end if; end if; end process;
  dut : entity work.keyboard generic map (G_GUARD_CYC => 300, G_HOLD_CYC => 1000)
        port map (clk, num, pn, positional, row, d, nmi);
  process
    variable n : natural := 0;
    -- read a SAM key: '0' = down
    procedure key(r, c : natural; variable v : out std_logic) is begin
      row <= (others => '1'); row(r) <= '0'; wait for 1 ns; v := d(c);
    end procedure;
    -- press k with modifiers: exactly this SAM key and these modifiers have to come out
    procedure chk(k : integer; sh, mg : boolean; r, c : natural; xsh, xsy : std_logic; name : string) is
      variable v, e : std_logic; variable seen, bad : boolean := false;
    begin
      if sh then pressed(15) <= '1'; end if; if mg then pressed(61) <= '1'; end if;
      wait for 2 us; pressed(k) <= '1';
      for i in 1 to 400 loop                          -- 40 us: the whole sequence
        wait for 100 ns;
        if i = 200 then pressed(k) <= '0'; end if;
        key(r, c, v);
        if v = '0' then
          bad := false;
          for rr in 0 to 7 loop for cc in 0 to 7 loop
            if rr = r and cc = c then e := '0';
            elsif rr = 0 and cc = 0 then e := not xsh;
            elsif rr = 7 and cc = 1 then e := not xsy;
            else e := '1'; end if;
            key(rr, cc, v);
            if v /= e then bad := true; end if;
          end loop; end loop;
          key(r, c, v);                               -- ignore the scan if the key went up meanwhile
          if v = '0' then
            assert not bad report "FAIL " & name severity failure;
            seen := true;
          end if;
        end if;
      end loop;
      assert seen report "FAIL " & name & ": never pressed" severity failure;
      pressed <= (others => '0'); wait for 30 us; row <= x"00"; wait for 1 ns;
      assert d = x"FF" report "FAIL " & name & ": not released" severity failure;
      n := n + 1;
    end procedure;
  begin
    wait for 2 us;
    -- straight keys
    chk(1,  false, false, 6, 0, '0', '0', "RETURN");      chk(10, false, false, 1, 0, '0', '0', "a");
    chk(10, true,  false, 1, 0, '1', '0', "A");           chk(10, false, true,  1, 0, '0', '1', "MEGA a");
    chk(8,  true,  false, 3, 2, '1', '0', "#");           chk(27, true,  false, 4, 2, '1', '0', "(");
    chk(47, false, false, 7, 5, '0', '0', ",");           chk(43, false, false, 4, 5, '0', '0', "-");
    -- translated keys
    chk(46, false, false, 3, 1, '1', '0', "@");           chk(46, true,  false, 3, 1, '1', '0', "SHIFT @");
    chk(49, false, false, 4, 6, '1', '0', "*");           chk(48, false, false, 6, 1, '0', '1', "pound");
    chk(55, false, false, 4, 5, '1', '0', "/");           chk(55, true,  false, 0, 2, '0', '1', "?");
    chk(55, false, true,  7, 7, '1', '0', "backslash");   chk(59, true,  false, 5, 6, '0', '0', "quote");
    chk(45, true,  false, 2, 3, '0', '1', "[");           chk(50, true,  false, 2, 4, '0', '1', "]");
    chk(45, false, true,  1, 3, '0', '1', "{");           chk(50, false, true,  1, 4, '0', '1', "}");
    chk(47, true,  false, 2, 0, '0', '1', "<");           chk(44, true,  false, 2, 1, '0', '1', ">");
    chk(47, false, true,  4, 0, '1', '0', "~");           chk(44, false, true,  4, 1, '0', '1', "|");
    chk(54, false, false, 6, 4, '0', '1', "^");           chk(35, true,  false, 1, 3, '0', '1', "SHIFT 0");
    chk(4,  false, false, 0, 5, '0', '0', "F1");          chk(4,  true,  false, 0, 6, '0', '0', "F2");
    chk(68, false, false, 2, 7, '0', '0', "F9");          chk(68, true,  false, 5, 7, '0', '0', "F0");
    -- layout "positions"
    positional <= '1'; wait for 2 us;
    chk(46, false, false, 5, 6, '0', '0', "pos @");       chk(55, false, false, 7, 7, '0', '0', "pos /");
    chk(43, true,  false, 4, 5, '1', '0', "pos SHIFT -"); chk(51, false, false, 2, 7, '0', '0', "pos CLR/HOME");
    positional <= '0'; wait for 2 us;
    -- a very short tap is stretched, and a held key stays down
    pressed(55) <= '1'; wait for 1 us; pressed(55) <= '0'; wait for 5 us; row <= "11101111"; wait for 1 ns;
    assert d(5) = '0' report "FAIL short tap" severity failure; wait for 40 us;
    pressed(55) <= '1'; wait for 200 us; row <= "11101111"; wait for 1 ns;
    assert d(5) = '0' report "FAIL held key" severity failure;
    -- another key ends the held one, comes out without SHIFT, and the held one does not come back
    pressed(10) <= '1'; wait for 20 us; row <= "11101100"; wait for 1 ns;
    assert d = "11111110" report "FAIL rollover" severity failure;
    row <= "11111110"; wait for 1 ns; assert d = x"FF" report "FAIL rollover SHIFT" severity failure;
    pressed <= (others => '0'); wait for 2 us;
    -- row 8 is always there, except when no row is selected
    pressed(73) <= '1'; wait for 2 us; row <= "11111110"; wait for 1 ns; assert d = "11111101" report "FAIL cursor up" severity failure;
    row <= x"FF"; wait for 1 ns; assert d = x"FF" report "FAIL row 8 mask" severity failure;
    pressed <= (others => '0'); pressed(75) <= '1'; wait for 2 us; assert nmi = '1' report "FAIL NMI" severity failure;
    report "ALL OK: " & integer'image(n) & " keys";
    std.env.finish;
  end process;
end;
