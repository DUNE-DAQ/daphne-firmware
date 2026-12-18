-- Mixed-language XSim test. Exercise the real CFD, counter and spy RAMs.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.daphne_package.all;
use work.daphne_subsystem_pkg.all;

entity spy_selftrigger_tb is
end entity;

architecture tb of spy_selftrigger_tb is
  signal clk, timing : std_logic := '0';
  signal reset : std_logic := '1';
  signal adc : array_5x9x16_type;
  signal samples : sample14_array_t(0 to 39);
  signal control : trigger_xcorr_control_t := TRIGGER_XCORR_CONTROL_NULL;
  signal result : trigger_xcorr_result_t;
  signal injected : std_logic_vector(39 downto 0) := (others => '0');
  signal pulses : std_logic_vector(39 downto 0) := (others => '0');
  signal stamp, tcount : std_logic_vector(63 downto 0);
  signal araddr, rdata : std_logic_vector(31 downto 0);
  signal arvalid, arready, rvalid : std_logic := '0';

  -- Independent expected bank order and source channel per diagnostic lane.
  type indices_t is array (natural range <>) of integer;
  constant PL_BANK : indices_t := (0, 4, 3, 2, 1);
  constant SOURCE : indices_t(0 to 39) := (
    4 => 0, 5 => 1, 6 => 2, 7 => 3, 12 => 8, 13 => 9, 14 => 10, 15 => 11,
    22 => 18, 23 => 19, 16 => 20, 17 => 21, others => -1
  );
begin
  clk <= not clk after 8 ns;
  control.enable <= '1';
  control.threshold_xc <= std_logic_vector(to_unsigned(1000, 28));
  control.adhoc <= x"07";
  control.ti_trigger <= x"07";
  control.ti_trigger_stbr <= timing;

  frontend : entity work.frontend_to_selftrigger_adapter
    port map (afe_dout_i => adc, trigger_samples_o => samples);
  channel : entity work.self_trigger_xcorr_channel
    port map (clock_i => clk, reset_i => reset, din_i => samples(18),
              timestamp_i => stamp, control_i => control, result_o => result);
  builder : entity work.stc3_record_builder
    port map (
      clock_i => clk, reset_i => reset, reset_st_counters_i => reset,
      ch_id_i => x"12", version_i => x"0", signal_delay_i => "00000",
      threshold_xc_i => control.threshold_xc, enable_i => '1', force_trigger_i => '0',
      din_i => samples(18), trigger_i => result, trailer_capture_i => '0',
      trailer_i => PEAK_DESCRIPTOR_TRAILER_NULL, trigger_count_o => tcount,
      frame_match_o => open, record_count_o => open, full_count_o => open,
      busy_count_o => open, packet_count_o => open, delayed_sample_o => open,
      ready_o => open, rd_en_i => '0', dout_o => open
    );

  pulse_sources : process (injected, result)
  begin
    pulses <= injected;
    pulses(18) <= result.sipm_trigger or injected(18);
  end process;

  spy : entity work.k26c_board_spy_capture_plane
    port map (
      clock_i => clk, reset_i => reset, software_trigger_i => '0', external_trigger_i => '0',
      trigger_source_i => "10", trigger_inhibit_i => '0', afe_dout_i => adc,
      sipm_trigger_i => pulses, timestamp_i => stamp, adhoc_i => x"07",
      ti_trigger_i => x"07", ti_trigger_stbr_i => timing,
      s_axi_aclk => clk, s_axi_aresetn => not reset,
      s_axi_awaddr => (others => '0'), s_axi_awprot => "000", s_axi_awvalid => '0',
      s_axi_awready => open, s_axi_wdata => (others => '0'), s_axi_wstrb => "0000",
      s_axi_wvalid => '0', s_axi_wready => open, s_axi_bresp => open,
      s_axi_bvalid => open, s_axi_bready => '1', s_axi_araddr => araddr,
      s_axi_arprot => "000", s_axi_arvalid => arvalid, s_axi_arready => arready,
      s_axi_rdata => rdata, s_axi_rresp => open, s_axi_rvalid => rvalid, s_axi_rready => '1'
    );

  stimulus : process
    constant FIRST_TICK : natural := 97;
    variable cfd_tick : integer := -1;
    variable original : array_5x9x16_type;
    variable expected : std_logic_vector(15 downto 0);
    procedure check_ram(bank, sample : natural; value : std_logic_vector(15 downto 0)) is
      variable lo : integer := (sample mod 2) * 16;
    begin
      araddr <= std_logic_vector(to_unsigned(bank * 4096 + (sample / 2) * 4, 32));
      arvalid <= '1';
      wait until rising_edge(clk) and arready = '1' for 160 ns;
      assert arready = '1' report "AXI address timeout" severity failure;
      arvalid <= '0';
      wait until rising_edge(clk) and rvalid = '1' for 160 ns;
      assert rvalid = '1' report "AXI read timeout" severity failure;
      assert rdata(lo+15 downto lo) = value
        report "bank " & integer'image(bank) & " sample " & integer'image(sample) &
               " expected " & to_hstring(value) & " got " & to_hstring(rdata(lo+15 downto lo))
        severity failure;
    end procedure;
  begin
    for a in 0 to 4 loop
      for lane in 0 to 8 loop
        original(a)(lane) := std_logic_vector(to_unsigned(16*a + lane + 1, 16));
      end loop;
    end loop;
    original(3)(2) := x"8000"; -- board channel 18, pedestal 8192
    adc <= original;
    stamp <= (others => '0');
    wait for 320 ns;
    reset <= '0';
    -- Timing at tick 160 opens the window one cycle later. RAM sample 0 = tick 97.
    for tick in 0 to 2240 loop
      stamp <= std_logic_vector(to_unsigned(tick, 64));
      timing <= '1' when tick = 160 else '0';
      adc(3)(2) <= x"9000" when tick >= 280 and tick < 288 else x"8000";
      injected <= (others => '0');
      -- Walk a one-cycle decision over all inputs, including unused channels.
      if tick >= 500 and tick < 540 then
        injected(tick - 500) <= '1';
      end if;
      wait until rising_edge(clk);
      if tick >= 100 then
        if result.sipm_trigger = '1' then
          assert tick > 280 and tick < 435 and cfd_tick = -1
            report "Unexpected, stretched or timing-induced SiPM pulse" severity failure;
          cfd_tick := tick;
        else
          assert result.sipm_trigger = '0' severity failure;
        end if;
        if tick = 224 or (cfd_tick >= 0 and tick = cfd_tick + 64) then
          assert result.trigger_pulse = '1' report "Missing delayed trigger" severity failure;
        else
          assert result.trigger_pulse = '0' report "Unexpected delayed trigger" severity failure;
        end if;
      end if;
      wait until falling_edge(clk);
    end loop;
    assert cfd_tick > 0 report "ADC did not produce a CFD pulse" severity failure;
    assert unsigned(tcount) = 2 report "Expected timing plus SiPM in TCount" severity failure;
    check_ram(45, 0, std_logic_vector(to_unsigned(FIRST_TICK, 16)));
    check_ram(29, 280 - FIRST_TICK, x"9000");
    check_ram(29, 288 - FIRST_TICK, x"8000");
    for tick in 159 to cfd_tick + 65 loop
      expected := x"0000";
      if tick = cfd_tick then expected := x"FFFC"; end if;
      check_ram(33, tick - FIRST_TICK, expected); -- channel 22
    end loop;
    for board in 0 to 4 loop
      check_ram(9*PL_BANK(board)+8, 0, original(PL_BANK(board))(8));
      for lane in 0 to 7 loop
        for src in 0 to 39 loop
          case SOURCE(8*board+lane) is
            when -1 => expected := original(PL_BANK(board))(lane);
            when others =>
              expected := x"0000";
              if SOURCE(8*board+lane) = src then expected := x"FFFC"; end if;
          end case;
          check_ram(9*PL_BANK(board)+lane, 500 + src - FIRST_TICK, expected);
        end loop;
      end loop;
    end loop;
    report "spy_selftrigger_tb passed, CFD tick " & integer'image(cfd_tick) severity note;
    std.env.finish;
  end process;
end architecture;
