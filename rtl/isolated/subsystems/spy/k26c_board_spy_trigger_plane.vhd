library ieee;
use ieee.std_logic_1164.all;

entity k26c_board_spy_trigger_plane is
  port (
    clock_i             : in  std_logic;
    reset_i             : in  std_logic;
    software_trigger_i  : in  std_logic;
    external_trigger_i  : in  std_logic;
    trigger_source_i    : in  std_logic_vector(1 downto 0);
    trigger_inhibit_i   : in  std_logic;
    adhoc_i             : in  std_logic_vector(7 downto 0);
    ti_trigger_i        : in  std_logic_vector(7 downto 0);
    ti_trigger_stbr_i   : in  std_logic;
    spy_trigger_o       : out std_logic
  );
end entity k26c_board_spy_trigger_plane;

architecture rtl of k26c_board_spy_trigger_plane is
  signal ti_trigger_en_s      : std_logic;
  signal ti_trigger_en0_s     : std_logic := '0';
  signal ti_trigger_en1_s     : std_logic := '0';
  signal ti_trigger_en2_s     : std_logic := '0';
  signal timing_trigger_s     : std_logic;
  signal software_trigger_d_s : std_logic := '0';
  signal external_trigger_d_s : std_logic := '0';
  signal timing_trigger_d_s   : std_logic := '0';
  signal software_event_s     : std_logic;
  signal external_event_s     : std_logic;
  signal timing_event_s       : std_logic;
  signal selected_event_s     : std_logic;
begin
  ti_trigger_en_s <= '1' when (ti_trigger_i = adhoc_i and ti_trigger_stbr_i = '1') else '0';

  trigger_sync_proc : process (clock_i)
  begin
    if rising_edge(clock_i) then
      if reset_i = '1' then
        ti_trigger_en0_s <= '0';
        ti_trigger_en1_s <= '0';
        ti_trigger_en2_s <= '0';
        software_trigger_d_s <= '0';
        external_trigger_d_s <= '0';
        timing_trigger_d_s <= '0';
      else
        ti_trigger_en0_s <= ti_trigger_en_s;
        ti_trigger_en1_s <= ti_trigger_en0_s;
        ti_trigger_en2_s <= ti_trigger_en1_s;
        software_trigger_d_s <= software_trigger_i;
        external_trigger_d_s <= external_trigger_i;
        timing_trigger_d_s <= timing_trigger_s;
      end if;
    end if;
  end process trigger_sync_proc;

  timing_trigger_s <= ti_trigger_en0_s or ti_trigger_en1_s or ti_trigger_en2_s;

  -- Convert synchronized source levels into events before source selection and
  -- inhibit. The history registers keep advancing while inhibited, so an event
  -- rejected by inhibit cannot be replayed when inhibit is removed.
  software_event_s <= software_trigger_i and not software_trigger_d_s;
  external_event_s <= external_trigger_i and not external_trigger_d_s;
  timing_event_s <= timing_trigger_s and not timing_trigger_d_s;

  with trigger_source_i select selected_event_s <=
    software_event_s                                      when "00",
    external_event_s                                      when "01",
    timing_event_s                                        when "10",
    software_event_s or external_event_s or timing_event_s when others;

  spy_trigger_o <= selected_event_s and not trigger_inhibit_i;
end architecture rtl;
