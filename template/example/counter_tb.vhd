-- Self-checking testbench for the counter.
-- Open this file and press "Simulate" (status bar) or Ctrl/Cmd+Shift+B.
--
-- The clock below runs forever, so the simulation is ended by the stop time.
-- The default is 1 ms; this line asks for less:
-- vhdl-run: --stop-time=500ns

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity counter_tb is
end entity counter_tb;

architecture behavior of counter_tb is
  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal en    : std_logic := '0';
  signal count : std_logic_vector(3 downto 0);
begin
  clk <= not clk after 5 ns;  -- 100 MHz

  uut : entity work.counter
    port map (clk => clk, rst => rst, en => en, count => count);

  stimulus : process
  begin
    wait until rising_edge(clk);
    rst <= '0';
    en  <= '1';
    for i in 1 to 20 loop
      wait until rising_edge(clk);
      wait for 1 ns;
      assert unsigned(count) = to_unsigned(i mod 16, 4)
        report "count is " & to_string(count) & ", expected " & integer'image(i mod 16)
        severity error;
    end loop;
    en <= '0';
    report "Counter test complete";
    wait;
  end process;
end architecture behavior;
