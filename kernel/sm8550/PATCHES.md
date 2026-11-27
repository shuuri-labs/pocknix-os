# kernel/sm8550 patches

What this SoC carries on top of ROCKNIX's sync and why, one entry per patch. How each patch
works is in its header.

## Base

Stock 7.2.10 + ROCKNIX `next` 6103571f67 (2026-10-11)

Pins are in `kernel/sm8550/kernel.conf`. Stack: `patches/10-mainline`, `20-version`, `30-sm8550`
(ROCKNIX's set plus our 1000+ numbers), then `kernel/common`.

ROCKNIX 1000+ (synced, not ours): 1000, 1002, 1003, 1005, 1020.

Last rebased: 2026-11-11 (DPU colour LUTs).

## Carried

### Gamepad and stick LEDs

- **1004** The gamepad works after resume: rsinput quiesces the MCU across suspend.
  Source: jaewun.
- **1009** The gamepad no longer dies on an unlucky resume: rsinput handshakes the MCU version
  before sending its report mode. Source: jaewun.
- **1063** Small stick movements are no longer dropped: rsinput reports at 250 Hz (MCU SET_PAR
  threshold 40 -> 6 counts, period 9 -> 4 ms). Source: values from armada PR #470 by diogotr7,
  carried as a separate patch so make sync cannot drop it.
- **1064** The rsinput trigger release reference is decoupled from the calibrated
  trigger_*_max, so calibration no longer costs trigger travel. Source: armada 1301, verbatim.
- **1065** rsinput reassembles UART frames instead of dropping them, so input after resume is
  not thrown away. Source: armada 0515, verbatim.
- **1068** The sn3112 stick LED driver powers down across system suspend. Applies: inert while
  our Odin 2 dts keeps both sn3112 nodes disabled. Source: armada 0054c.

### Suspend (s2idle stack 2)

- **1055** The gamepad MCU supply is cut across suspend. Source: armada PR #545.
- **1056** The htr3212 stick LEDs get PM ops, so they release the rail they share with the MCU.
  Source: armada PR #545. Drop: once the synced driver carries the PM ops (ROCKNIX's sm8750
  copy already does).
- **1057, 1058, 1059** The ADSP graphs are released across suspend, so an open sound no longer
  keeps the ADSP awake. Trap: 1059 is rebased onto ROCKNIX 0612 and needs 1058, so 1057-1059
  stay together. Source: armada PR #545.
- **1116** The SoC reaches CX collapse and DDR self-refresh in sleep: the gcc-sm8550 PCIe
  controller and PHY GDSCs power off instead of holding retention, whose NoC vote kept DDR awake.
  Needs: kernel/common 1101-1108 (the LPASS votes must go too). Trap: it replaced the PCIe suspend
  OPP floor (1049), which made s2idle safe; a wake hang after this points here.
  Source: armada 0566.

### Display, touch, GPU

- **1021** The RP6 panel exposes only its 120Hz mode. Source: ours.
- **1050** edt-ft5x06 power is retained in suspend (Thor's lower touchscreen). Needs: ROCKNIX
  0053. Source: jaewun.
- **1051** sm8550.dtsi gains the lowest GPU OPP. Source: Thorch contributors.
- **1115** The Thor's lower panel is far brighter than the upper one at the same backlight
  percentage, whoever writes it (PowerDevil, Steam, a plain sysfs write). The driver bends the
  requested level through a per-panel gamma and floor from the devicetree. Needs: ROCKNIX 0057.
  Applies: Thor only. Drop: when the Thor moves to the upstream ch13726a driver. Source: ours.
- **1121, 1122, 1123** Night mode and the colour sliders reach directly scanned-out games, with
  no GPU composite: the DPU's LUTDMA engine loads the DSPP inverse gamma and 17^3 gamut, exposed
  as CRTC `DEGAMMA_LUT` (256) and `DPU_3D_LUT`; 1122/1123 name the engine's `lutdma` register
  range in sm8550.dtsi. Applies: DPU 9.0+ catalogs; without the `lutdma` reg, or when the engine
  fails to start, the properties are simply not exposed. Trap: alone, a change in whether the CRTC
  needs a DSPP (CTM, GAMMA_LUT too) is a modeset, which can freeze the RP6 panel (1124 keeps the
  DSPPs instead). Source: armada 0068-0070, verbatim.
- **1124** Plasma Night Light no longer freezes the RP6 panel when it turns on or off: where the
  DSPP LUT blocks are driven, an enabled CRTC keeps its DSPPs, so a colour change is no modeset
  while it holds them (elsewhere colour-off keeps the DSPP until the next modeset). A CRTC that
  wants no colour still lights when the DSPPs are all taken. Needs: 1121. Trap: DSPPs go to
  whoever lights first; a CRTC lit without one refuses colour until a modeset frees a pair, and
  that modeset is the freeze-prone kind (Thor + DP dock, untested). Source: ours.
- **1127** A command-mode panel that lost a frame comes back on the first mode switch instead of the
  second: a failed display-off is reported and then ignored, so the panel core stops keeping the
  panel marked enabled and stops skipping the next enable, backlight included. Applies: Thor,
  Odin 2 Portal (the driver exists per SoC; only sm8550 carries the patch, and only the Thor's
  icna3520 has been seen to wedge). Trap: the DSI controller is still wedged while the panel's
  disable runs, so its DCS writes fail by design; unprepare drops the rails and resets the panel,
  and prepare re-sends the init sequence. Source: ours.
- **1130** A plane that is already running keeps its SSPP. The DPU gave a plane the lowest free
  matching pipe, so with both CRTCs lit the upper cursor re-bound from SSPP 12 to 11, its frame
  never completed, and the panel showed static until a modeset. Applies: sm8550. Trap: a plane
  whose current pipe no longer fits (scaling, YUV, rotation) is still moved, and a move is still
  unsafe. Source: ours.

### Haptics

- **1081** The RP6 LRA rumbles at its own resonance: qcom-hv-haptics checks the calibrated LRA
  period against the board's `qcom,lra-period-us` (10%) and falls back to it, instead of
  ROCKNIX's fixed 185-215 Hz window and forced 205 Hz (the RP6 LRA calibrates at ~173 Hz).
  Source: ours.
- **1117** A gain update queued just before sleep no longer runs into resume: haptics suspend
  cancels the set-gain work with the playback and stop work. Needs: ROCKNIX 1005. Source: the
  suspend hunk of armada 1003.
- **1131** Rumble stops when the client says stop: a zero-level upload of a constant effect
  cuts the drive and then disables play, 200ms apart. Before, it left the LRA's stop delayed
  by 5s (its `dev_dbg` says 500ms, the code says 5000), so a faded rumble outlived the
  client's stop by five seconds. The gap between the two halves is not polish:
  `haptics_enable_play(false)` clears PLAY_EN and `haptics_wait_brake_complete()` then polls
  HPWR_INTF for `HPWR_DISABLED` inside a window of brake_length + t_lra (~15ms at this
  board's `qcom,lra-period-us = <5880>`). Disabling while the coil is still driven leaves the
  interface at `HPWR_READY` for the whole window, the poll times out, and the driver toggles
  HAPTICS_EN as its fallback. `haptics_playback()`'s ignoring `EV_FF` value 0 is left alone:
  the rsinput bridge sends a zero playback value to `haptics_erase()`, which already stops.
  Needs: ROCKNIX 1002, 1005. Source: ours.

## Edits to synced files

The local delta `kernel/sm8550/sync-keep` restores after each make sync.

- `kernel/sm8550/dts/qcom/qcs8550-ayn-common.dtsi`: sdhc_2 without `sdhci-caps-mask` (UHS-I
  SDR104 on stock sdhci-msm, as armada carries it); rail and WAKE# constraints, bob1 LPM, and the
  gamepad MCU on vdd_mcu_3v3 without always-on (armada PR #545); volume up is no wake source, so
  a press in a bag no longer wakes the device (armada's ayn-common dts patch); `&mdss_dp0_out`
  declares HBR3 link rates, without which the msm DP bridge caps the two-lane link at HBR2 and a
  4K60 sink never gets a 4K60 mode (ours).
- `kernel/sm8550/dts/qcom/qcs8550-ayn-odin2.dts`: `&vreg_l12b_1p8` always-on (armada 8675d40:
  the panel draws over a watt in sleep with its IO supply cut).
- `kernel/sm8550/dts/qcom/qcs8550-ayn-thor.dts`: touchscreens without `touchscreen-swapped-x-y`
  / `touchscreen-inverted-x` (armada's Thor dts patch: gamescope and kwin rotate touch by the
  panel orientation, so a kernel-side rotation landed touch 90 degrees off); the lid wakes only
  on opening, with a pull-up on its open-drain hall line, so closing it on a sleeping Thor no
  longer wakes it (same armada patch); the lower panel's brightness curve properties
  (`pocknix,brightness-gamma-milli`, `pocknix,brightness-min`), per unit (1115); haptics driven
  as an LRA (no `use-erm`, 1300 mV node and effects 0-5, the stock Android drive; thorch PR #40).
- `kernel/sm8550/dts/qcom/qcs8550-retroidpocket-rp6.dts`: haptics driven as an LRA (no
  `use-erm`, 1300 mV node and effect drive, effect auto-res off, stock effect_0 pattern; armada
  PR #694, values from the stock Android board-id 0x1001f overlay). Nova and top-dpad include
  rp6.dts and inherit it.
- Deleted: 20-version/0011 adc-tm5 (already in 7.2.x stable), 20-version/9999 (perf rust
  target, perf not built), 30-sm8550/0502 IPCC IRQF_NO_SUSPEND removal (kernel/common 1095
  keeps the doorbell live in s2idle instead).

## Not taken

- Auto-recovery in the DPU after a command-mode kickoff timeout: the timeout path clears its own
  reset flag, so nothing later can tell it happened; 1127 makes the user's next modeset enough.

## Retired numbers

- 1049 (PCIe suspend OPP in sm8550.dtsi)
