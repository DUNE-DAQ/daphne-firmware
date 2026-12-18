library ieee;
use ieee.std_logic_1164.all;

library work;
use work.daphne_package.all;
use work.daphne_subsystem_pkg.all;

entity k26c_board_spy_capture_plane is
  port (
    clock_i             : in  std_logic;
    reset_i             : in  std_logic;
    software_trigger_i  : in  std_logic;
    external_trigger_i  : in  std_logic;
    trigger_source_i    : in  std_logic_vector(1 downto 0);
    trigger_inhibit_i   : in  std_logic;
    afe_dout_i          : in  array_5x9x16_type;
    sipm_trigger_i      : in  std_logic_vector(39 downto 0);
    timestamp_i         : in  std_logic_vector(63 downto 0);
    adhoc_i             : in  std_logic_vector(7 downto 0);
    ti_trigger_i        : in  std_logic_vector(7 downto 0);
    ti_trigger_stbr_i   : in  std_logic;
    s_axi_aclk         : in  std_logic;
    s_axi_aresetn      : in  std_logic;
    s_axi_awaddr       : in  std_logic_vector(31 downto 0);
    s_axi_awprot       : in  std_logic_vector(2 downto 0);
    s_axi_awvalid      : in  std_logic;
    s_axi_awready      : out std_logic;
    s_axi_wdata        : in  std_logic_vector(31 downto 0);
    s_axi_wstrb        : in  std_logic_vector(3 downto 0);
    s_axi_wvalid       : in  std_logic;
    s_axi_wready       : out std_logic;
    s_axi_bresp        : out std_logic_vector(1 downto 0);
    s_axi_bvalid       : out std_logic;
    s_axi_bready       : in  std_logic;
    s_axi_araddr       : in  std_logic_vector(31 downto 0);
    s_axi_arprot       : in  std_logic_vector(2 downto 0);
    s_axi_arvalid      : in  std_logic;
    s_axi_arready      : out std_logic;
    s_axi_rdata        : out std_logic_vector(31 downto 0);
    s_axi_rresp        : out std_logic_vector(1 downto 0);
    s_axi_rvalid       : out std_logic;
    s_axi_rready       : in  std_logic
  );
end entity k26c_board_spy_capture_plane;

architecture rtl of k26c_board_spy_capture_plane is
  type channel_list_t is array (natural range <>) of natural range 0 to 39;
  constant SIPM_CHANNELS_C : channel_list_t := (0, 1, 2, 3, 8, 9, 10, 11, 18, 19, 20, 21);
  signal spy_data_s    : array_5x9x16_type;
  signal spy_trigger_s : std_logic;
begin
  -- Coldbox diagnostic: replace only the unused spy lanes opposite each SiPM.
  -- Both paths enter the same pretrigger delay. Keep the ADC bus untouched.
  spy_data_proc : process (afe_dout_i, sipm_trigger_i)
    variable data_v : array_5x9x16_type;
    variable ch_v   : natural range 0 to 39;
  begin
    data_v := afe_dout_i;
    for idx in SIPM_CHANNELS_C'range loop
      ch_v := SIPM_CHANNELS_C(idx);
      -- The server decodes bits 15:2 of each spy sample as a 14-bit ADC.
      data_v(BOARD_TO_PL_AFE_C(ch_v / 8))((ch_v + 4) mod 8) :=
        (15 downto 2 => sipm_trigger_i(ch_v), 1 downto 0 => '0');
    end loop;
    spy_data_s <= data_v;
  end process spy_data_proc;

  spy_trigger_plane_inst : entity work.k26c_board_spy_trigger_plane
    port map (
      clock_i            => clock_i,
      reset_i            => reset_i,
      software_trigger_i => software_trigger_i,
      external_trigger_i => external_trigger_i,
      trigger_source_i   => trigger_source_i,
      trigger_inhibit_i  => trigger_inhibit_i,
      adhoc_i            => adhoc_i,
      ti_trigger_i       => ti_trigger_i,
      ti_trigger_stbr_i  => ti_trigger_stbr_i,
      spy_trigger_o      => spy_trigger_s
    );

  spy_buffer_plane_inst : entity work.k26c_board_spy_buffer_plane
    port map (
      clock_i       => clock_i,
      reset_i       => reset_i,
      spy_trigger_i => spy_trigger_s,
      afe_dout_i    => spy_data_s,
      timestamp_i   => timestamp_i,
      s_axi_aclk    => s_axi_aclk,
      s_axi_aresetn => s_axi_aresetn,
      s_axi_awaddr  => s_axi_awaddr,
      s_axi_awprot  => s_axi_awprot,
      s_axi_awvalid => s_axi_awvalid,
      s_axi_awready => s_axi_awready,
      s_axi_wdata   => s_axi_wdata,
      s_axi_wstrb   => s_axi_wstrb,
      s_axi_wvalid  => s_axi_wvalid,
      s_axi_wready  => s_axi_wready,
      s_axi_bresp   => s_axi_bresp,
      s_axi_bvalid  => s_axi_bvalid,
      s_axi_bready  => s_axi_bready,
      s_axi_araddr  => s_axi_araddr,
      s_axi_arprot  => s_axi_arprot,
      s_axi_arvalid => s_axi_arvalid,
      s_axi_arready => s_axi_arready,
      s_axi_rdata   => s_axi_rdata,
      s_axi_rresp   => s_axi_rresp,
      s_axi_rvalid  => s_axi_rvalid,
      s_axi_rready  => s_axi_rready
    );
end architecture rtl;
