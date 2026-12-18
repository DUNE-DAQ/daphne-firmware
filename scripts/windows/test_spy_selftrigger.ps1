# Run with Vivado 2024.1 on PATH. Only simulator products go in build/.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$work = New-Item -ItemType Directory -Force -Path "$root/build/spy-selftrigger-xsim"
Push-Location $work.FullName
try {
    $ip = '../../ip_repo/daphne_ip/rtl'
    $rtl = '../../rtl/isolated'
    $st = "$ip/selftrig"
    $spy = "$rtl/subsystems/spy"
    $trigger = "$rtl/subsystems/trigger"
    $sources = @(
        "$ip/daphne_package.vhd"
        "$rtl/common/daphne_subsystem_pkg.vhd"
        "$rtl/common/primitives/fixed_delay_line.vhd"
        "$rtl/common/primitives/configurable_delay_line.vhd"
        "$rtl/common/primitives/sync_fifo_fwft.vhd"
        "$st/eia_selftrig/dsp_xc.vhd"
        "$st/eia_selftrig/st_xc.vhd"
        "$st/peak_descriptor_import/Configurable_CFD.vhd"
        "$st/xcorr_import/hpf_pedestal_recovery_filter_trigger.vhd"
        "$st/trig_xc.vhd"
        "$trigger/self_trigger_xcorr_channel.vhd"
        "$trigger/stc3_record_builder.vhd"
        "$trigger/afe_capture_to_trigger_bank.vhd"
        "$trigger/frontend_to_selftrigger_adapter.vhd"
        "$ip/spy/spyram.vhd"
        "$ip/spy/spybuff.vhd"
        "$ip/spy/spybuffers.vhd"
        "$spy/spy_buffer_boundary.vhd"
        "$spy/k26c_board_spy_buffer_plane.vhd"
        "$spy/k26c_board_spy_trigger_plane.vhd"
        "$spy/k26c_board_spy_capture_plane.vhd"
        "../../tests/logic/spy_selftrigger_tb.vhd"
    )
    xvlog "$st/xcorr_import/k_low_pass_filter.v" "$st/xcorr_import/IIRFilter_afe_integrator_optimized.v"
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    xvhdl --2008 @sources
    if ($LASTEXITCODE) { throw 'xvhdl failed' }
    xelab -mt off -L xpm -L unisims_ver work.spy_selftrigger_tb -s spy_selftrigger
    if ($LASTEXITCODE) { throw 'xelab failed' }
    xsim spy_selftrigger -runall -log simulation.log
    if ($LASTEXITCODE -or !(Select-String -Quiet -SimpleMatch 'spy_selftrigger_tb passed' simulation.log)) {
        throw 'Spy self-trigger simulation failed'
    }
} finally {
    Pop-Location
}
