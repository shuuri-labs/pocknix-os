# kernel/sm8250 patches

What this SoC carries on top of ROCKNIX's sync and why, one entry per patch. How each patch
works is in its header.

## Base

Stock 7.2.10 + ROCKNIX `next` 6103571f67 (2026-10-11)

Pins are in `kernel/sm8250/kernel.conf`. Stack: `patches/10-mainline`, `20-version`, `30-sm8250`
(ROCKNIX's set: retroid-gamepad MCU, CH13726A + Visionox panels, pm8150b charger + PR swap + DP
audio, wsa881x, jack-detect, SDE rotator + QSEED set from ROCKNIX PR #3377, 9998-gpu-tuning OC
ladder + ACD + bw votes; plus our 1000+ numbers), then `kernel/common`.

ROCKNIX 1000+ (synced, not ours): none.

Last rebased: 2026-11-06 (s2idle stack 3).

## Carried

### Gamepad

- **1069** Home works as a chord modifier (Guide+A on the Flip 2): retroid-gamepad stretches the
  firmware's fixed home pulse. Trap: pocknix-bsp-sm8250 writes `home_pulse_stretch_ms` per board,
  so keep the param name and 0 = off. Source: ours.

### Boot

- **1119** Linux can restart into the bootloader's menu on every sm8250 board: pm8150's PON gets the
  Qualcomm ABL reboot modes (bootloader 0x2, recovery 0x1), as pmk8550 already has for sm8550.
  Source: ours.

### Suspend

- **1097** Lets Linux vote XO off in sleep, together with 1098; no drain change on its own yet:
  camcc-sm8250 no longer keeps XO voted on for a camera clock nothing uses. Needs: 1098.
  Source: ours; goes upstream (`clk: qcom`). Drop: once mainline has it.
- **1098** Lets Linux vote XO off in sleep, together with 1097; no drain change on its own yet.
  Needs: 1097. Source: ours; goes upstream (`drm/msm/dsi`). Drop: once mainline has it.
- **1118** DDR can self-refresh in sleep: the CPU to DDR interconnect votes are tagged active-only,
  so they leave the sleep set. Source: gennro, via kettlelinux 0114 and armada 0568.
- **1151** The htr3212 stick LEDs get PM ops, so they release the rail they share with the MCU.
  Source: armada PR #545, same as SM8550 1056. Drop: once the synced driver carries the PM ops
  (ROCKNIX's sm8750 copy already does).
- **1152** The gamepad MCU releases its supply during sleep and reinitializes over UART on resume.
  Applies: the Flip 2 dts supplies `vdd-supply`. Source: ours.

- **1145** LPASS core clock votes leak and unvotes misparse their reply: q6afe treats the vote
  reply as a status result instead of the client_handle to unvote with. Source: Val Packett, via
  local elish bring-up. Needs: 1146 to complete unvotes.
- **1146** The LPASS core HW devote reply is handled synchronously so runtime suspend does not
  log an unknown command and leak the vote. Source: Ondřej Herman, via local elish bring-up.
  Needs: 1145.
- **1147** The legacy dwc3-qcom glue no longer re-enables clocks and the USB-to-DDR vote on resume
  when it was already runtime suspended, so the vote leaves the sleep set. Source: Ondřej Herman,
  via local elish bring-up.
- **1149** PCIe0 (QCA6390 Wi-Fi) masks PARF link-up/LTR interrupts and clears their status before
  teardown, so the PCIe link can power collapse after Wi-Fi use. Source: Ondřej Herman, via local
  elish bring-up. Applies: sm8250 PARF registers.
- **1150** The sm8250 LPASS LPI pinctrl force-suspends across system sleep, releasing the
  last LPASS clock prepare counts held by runtime-active SoundWire masters. Source: Ondřej
  Herman, via local elish bring-up.

### Charger and battery

- **1070** Rebinding the pm8150b charger no longer fails probe: the wakeirq no longer leaks.
  Source: ROCKNIX PR #3417 0020, verbatim, renumbered. Drop: swap for ROCKNIX's copy once merged.
- **1071** Charging can stop at a chosen level: opt-in charge_control thresholds.
  Source: ROCKNIX PR #3417 0022, verbatim, renumbered. Drop: swap for ROCKNIX's copy once merged.
- **1072** The charger range checks the battery info it programs. Source: ROCKNIX PR #3417 0023,
  verbatim, renumbered. Drop: swap for ROCKNIX's copy once merged.
- **1073** A USB-PD charger no longer leaves the battery draining: the charger handles a USB-PD
  sink input limit. Source: ROCKNIX PR #3417 0024, verbatim, renumbered. Drop: swap for ROCKNIX's
  copy once merged.
- **1084** UPower gets an energy level and Steam a time remaining: qcom_fg reports CHARGE_FULL as
  the design capacity and CHARGE_NOW as state of charge times it (-ENODATA without a design
  capacity). Source: ours.
- **1085** The battery no longer shows as discharging while it charges: pm8150b charger ONLINE
  reads 0/1 instead of the raw plug-in bit (16), which UPower rejected. Source: ours, fixing
  ROCKNIX's own 0011; goes to ROCKNIX. Drop: once their 0011 carries it (the sync's apply check
  then fails it as already applied).
- **1086** Steam keeps the charging indicator after plug-in: qcom_fg CURRENT_NOW is negated so
  charging reads positive. Source: ours, fixing ROCKNIX's own 0011; goes to ROCKNIX. Drop: once
  their 0011 carries it (the sync's apply check then fails it as already applied).
- **1120** Unplugging the charger while the device sleeps no longer leaves it looking plugged in
  (Steam's plug icon, a fan floor running on battery in the next sleep): pmic-typec rereads CC and
  VBUS on resume, since its Type-C interrupts are not wake sources and an edge in s2idle is lost.
  Source: ours; goes upstream (usb typec).

### Display and audio

- **1079** Dock stereo survives on USB-C DisplayPort: q6afe sends the HDMI-over-DP stream index
  and controller index (both 0) before it starts port 0x6020, as Android's q6afe does. Without
  them the DSP copied front left to both channels. Source: ours, from Android's q6afe; goes
  upstream (ASoC).
- **1125** Night mode and Steam's colour sliders cost no GPU time, and vibrance applies: the DSPP
  inverse gamma (IGC v3.1) and 17^3 gamut (v4.2) are driven with plain register writes and exposed
  as a 256-entry `DEGAMMA_LUT` and `DPU_3D_LUT`, the CRTC contract gamescope 0016 drives. Trap:
  neither block has a second bank, so each table change shows one frame mixing the old and new
  tables (never a black frame). Trap: alone, a change in whether the CRTC needs a DSPP is a
  modeset (1126 keeps the DSPPs). Trap: a compositor that does not know `DPU_3D_LUT` (KWin) leaves
  it as found, so a killed gamescope would leave Plasma with the 3D LUT on and the IGC off; a
  clean gamescope exit clears it, and so does pocknix-session between compositors. Trap: an IGC
  output never CRC-matches a painted frame (neighbouring samples feed a solid input), so test the
  IGC with impulse tables.
  Source: ours, table layouts measured by encoder CRC.
- **1156** Xiaomi Mi Pad 5 Pro (elish) lights its CSOT panel in dual-DSI bonded mode: reapply the
  PLL init fix (`pll_enable_cnt` refcounts the shared DSI0 PLL instead of resetting it on each
  PHY enable), which mainline 7.2.10 had reverted. Source: Jianhua Lu, postmarketOS linux-sm8250.
- **1126** KWin Night Light should not freeze a command-mode DSC panel (the Visionox RP5) when it
  turns on or off: an enabled CRTC keeps its DSPPs, so a colour change is no modeset while it
  holds them. Needs: 1125. Trap: msm's atomic check still forces a modeset when CTM turns on or
  off (KWin on the RP5 drives GAMMA_LUT only). Trap: no 2-LM topology (Visionox, a DP display)
  has run it, nor the IGC skip mask for DSPP1-3. Source: ours, sm8550 1124 carried to sm8250.

- **1153** Xiaomi Mi Pad 5 Pro (elish) gets its NT36523 SPI touchscreen: the no-flash
  Novatek driver binds to `novatek,NVT-ts-spi` and loads novatek/nt36523-{boe,csot}.bin.
  Source: postmarketOS linux-sm8250 tree, carried for elish.
- **1154** The SM8250 machine driver gains TDM DAI setup (8 slots at 32 bits) so elish's
  TERTIARY_TDM_RX_0 path can drive the CS35L41 speaker array. Source: postmarketOS linux-sm8250
  tree, carried for elish.
- **1155** Each CS35L41 amplifier is mapped to its TDM RX channel (left amps slot 0, right amps
  slot 2): the DT lists left amps first, and the codec's RX slot register is a channel selector
  rather than a TDM slot index. Source: ours, measured on elish.

## Edits to synced files

The local delta `kernel/sm8250/sync-keep` restores after each make sync.

- `kernel/sm8250/patches/30-sm8250/0105-drm-panel-visionox-vtdr6130-add-sm8250.patch`: ROCKNIX's
  Visionox sm8250 compatible, with a 60Hz-first mode table exposed as the single mode.
- `kernel/sm8250/dts/qcom/sm8250-retroidpocket-common.dtsi`: ROCKNIX's fan rework and its two
  includes left out (see Not taken).
- `kernel/sm8250/dts/qcom/sm8250-retroidpocket-rp5.dts`: RP5 `&battery` 5000 mAh, and the RP5
  and Flip 2 (its dts includes the RP5's) charge at up to 27 W from a USB-PD charger: the port also
  offers to sink 9 V 3 A and the battery takes 3 A (the driver default is half the capacity). Not
  in the common dtsi, which also builds boards Pocknix does not ship. Needs: 1073 (without its
  adapter allowance 9 V input reads as over-voltage). Source: ROCKNIX PR #3386 (the 9 V PDO).
- `kernel/sm8250/dts/qcom/sm8250-retroidpocket-flip2.dts`: the lid wakes only on opening, so
  closing it on a sleeping Flip 2 no longer wakes it (armada's Flip 2 dts). Give the gamepad
  a `vdd-supply` and let the shared `vreg_mcu_3v3` rail switch off in sleep. Needs: 1151, 1152.
- `kernel/sm8250/dts/qcom/sm8250-xiaomi-elish-common.dtsi`: postmarketOS linux-sm8250 elish
  common DT (touchscreen, CS35L41 amplifiers, TDM sound card, battery); camera nodes left out
  because their sm8250.dtsi pinctrl states are not in this tree.
- `kernel/sm8250/dts/qcom/sm8250-xiaomi-elish-csot.dts` / `kernel/sm8250/dts/qcom/sm8250-xiaomi-elish-boe.dts`: the two
  panel variants, each enabling the touchscreen node with its firmware name.
- Deleted: 20-version/0011 adc-tm5 (already in 7.2.x stable), 20-version/9999 (perf rust
  target, perf not built).

## Not taken

- ROCKNIX's fan rework in retroidpocket-common.dtsi (9 cooling levels, tach on gpio0) and its
  `sm8250-pwm-fan-cooling.dtsi` include: pocknix-fancontrol owns pwm1.
- The `sm8250-sde-rotator.dtsi` include: gamescope's three rotated planes paced at 30 fps through
  the SDE rotator.

## Retired numbers

None.
