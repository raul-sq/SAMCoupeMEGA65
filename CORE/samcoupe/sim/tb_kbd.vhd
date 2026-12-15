library ieee; use ieee.std_logic_1164.all;
entity tb_kbd is end;
architecture t of tb_kbd is
  signal clk : std_logic := '0'; signal num : integer range 0 to 79 := 0; signal pn : std_logic := '1';
  signal row, d : std_logic_vector(7 downto 0); signal nmi : std_logic;
  signal pressed : std_logic_vector(79 downto 0) := (others => '0');
begin
  clk <= not clk after 5 ns;
  pn <= not pressed(num);
  process(clk) begin if rising_edge(clk) then if num = 79 then num <= 0; else num <= num + 1; end if; end if; end process;
  dut : entity work.keyboard port map (clk, num, pn, row, d, nmi);
  process
    procedure chk(k : integer; r : std_logic_vector(7 downto 0); exp : std_logic_vector(7 downto 0); name : string) is begin
      pressed <= (others => '0'); pressed(k) <= '1'; row <= r; wait for 2 us;
      assert d = exp report "FALLO " & name severity failure; report "ok " & name;
    end procedure;
  begin
    row <= x"FF"; wait for 2 us; assert d = x"FF" report "reposo" severity failure;
    chk(1,  "10111111", "11111110", "RETURN fila 6 bit 0");
    chk(10, "11111101", "11111110", "A fila 1 bit 0");
    chk(60, "01111111", "11111110", "SPACE fila 7 bit 0");
    chk(51, "11111011", "01111111", "CLR/HOME -> F9 fila 2 bit 7");
    chk(73, "11111110", "11111101", "cursor arriba fila 8 bit 1 (cualquier fila)");
    chk(73, "11111111", "11111111", "fila 8 enmascarada con FF");
    chk(15, "11111110", "11111110", "SHIFT fila 0 bit 0");
    chk(10, "10111111", "11111111", "A no aparece en fila 6");
    pressed <= (others => '0'); pressed(75) <= '1'; wait for 2 us; assert nmi = '1' report "NMI" severity failure; report "ok RESTORE -> NMI";
    std.env.finish;
  end process;
end;
