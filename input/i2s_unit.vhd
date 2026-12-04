-------------------------------------------------------------------------------
-- i2s_unit.vhd: VHDL RTL model for the i2s_unit.
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity i2s_unit is
  port (
    clk       : in  std_logic;
    rst_n     : in  std_logic;
    play_in   : in  std_logic;
    tick_in   : in  std_logic;
    audio0_in : in  std_logic_vector(23 downto 0);
    audio1_in : in  std_logic_vector(23 downto 0);
    req_out   : out std_logic;
    ws_out    : out std_logic;
    sck_out   : out std_logic;
    sdo_out   : out std_logic
  );
end i2s_unit;

architecture RTL of i2s_unit is

  -- mode control
  signal play_mode    : std_logic;
  signal stop_pending : std_logic;

  -- timing counter
  signal cnt          : unsigned(8 downto 0);

  -- ws register
  signal ws_reg       : std_logic;

  -- data registers
  signal in_reg       : std_logic_vector(47 downto 0);
  signal sh_reg       : std_logic_vector(47 downto 0);

  -- decode signals
  signal sck_phase    : unsigned(2 downto 0);
  signal sck_int      : std_logic;
  signal sck_fall     : std_logic;

  signal load_pulse   : std_logic;
  signal shift_pulse  : std_logic;
  signal ws_toggle    : std_logic;
  signal end_frame    : std_logic;
  signal req_pulse    : std_logic;

begin

  -----------------------------------------------------------------------------
  -- Combinational decode
  -----------------------------------------------------------------------------
  sck_phase <= cnt(2 downto 0);

  sck_int  <= '1' when (sck_phase < to_unsigned(4, sck_phase'length)) else '0';

  sck_fall <= '1' when (play_mode = '1' and sck_phase = to_unsigned(3, sck_phase'length)) else '0';

  -- Load once per stereo frame, at the first falling edge
  load_pulse <= '1' when (sck_fall = '1' and cnt = to_unsigned(3, cnt'length)) else '0';

  -- Shift on all other falling edges
  shift_pulse <= '1' when (sck_fall = '1' and load_pulse = '0') else '0';

  -- Toggle WS after 24 bits and at frame boundary
  ws_toggle <= '1' when (sck_fall = '1' and
                         (cnt = to_unsigned(187, cnt'length) or
                          cnt = to_unsigned(379, cnt'length))) else '0';

  -- End of frame
  end_frame <= '1' when (sck_fall = '1' and cnt = to_unsigned(379, cnt'length)) else '0';

  -- Request next sample once per frame, at the end of current frame
  req_pulse <= '1' when (sck_fall = '1' and
                         cnt = to_unsigned(379, cnt'length) and
                         play_in = '1') else '0';

  -----------------------------------------------------------------------------
  -- Outputs
  -----------------------------------------------------------------------------
  sck_out <= sck_int when play_mode = '1' else '0';
  ws_out  <= ws_reg  when play_mode = '1' else '0';
  sdo_out <= sh_reg(47) when play_mode = '1' else '0';
  req_out <= req_pulse;

  -----------------------------------------------------------------------------
  -- Sequential logic
  -----------------------------------------------------------------------------
  process(clk, rst_n)
  begin
    if rst_n = '0' then
      play_mode    <= '0';
      stop_pending <= '0';
      cnt          <= (others => '0');
      ws_reg       <= '0';
      in_reg       <= (others => '0');
      sh_reg       <= (others => '0');

    elsif rising_edge(clk) then

      if play_mode = '0' then
        stop_pending <= '0';
        cnt          <= (others => '0');
        ws_reg       <= '0';
        in_reg       <= (others => '0');
        sh_reg       <= (others => '0');

        if play_in = '1' then
          play_mode <= '1';
          cnt       <= (others => '0');
          ws_reg    <= '0';
        else
          play_mode <= '0';
        end if;

      else
        if play_in = '0' then
          stop_pending <= '1';
        else
          stop_pending <= '0';
        end if;

        if (tick_in = '1' and play_in = '1') then
          in_reg <= audio0_in & audio1_in;
        end if;

        if load_pulse = '1' then
          sh_reg <= in_reg;
        elsif shift_pulse = '1' then
          sh_reg <= sh_reg(46 downto 0) & '0';
        end if;

        if ws_toggle = '1' then
          ws_reg <= not ws_reg;
        end if;

        if cnt = to_unsigned(383, cnt'length) then
          cnt <= (others => '0');
        else
          cnt <= cnt + 1;
        end if;

        if (end_frame = '1' and stop_pending = '1') then
          play_mode    <= '0';
          stop_pending <= '0';
          cnt          <= (others => '0');
          ws_reg       <= '0';
          in_reg       <= (others => '0');
          sh_reg       <= (others => '0');
        end if;
      end if;
    end if;
  end process;

end RTL;
