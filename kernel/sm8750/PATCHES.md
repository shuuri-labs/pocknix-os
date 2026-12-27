# kernel/sm8750 patches

What this SoC carries on top of ROCKNIX's sync and why, one entry per patch. How each patch
works is in its header. Community-maintained (AYN Odin 3, from #81).

## Base

Stock 7.2.10 + ROCKNIX `next` 6103571f67 (2026-10-11)

Pins are in `kernel/sm8750/kernel.conf`. Stack: `patches/10-mainline`, `20-version`, `30-sm8750`
(ROCKNIX's set plus our 1000+ numbers), then `kernel/common`.

ROCKNIX 1000+ (synced, not ours): 1000, 1001, 1002, 1004, 1300.

Last rebased: 2026-11-11 (onto main with the shared OpenABL kit).

## Carried

### Display

- **1195, 1196, 1197** Night mode, the colour sliders and HDR output reach directly scanned-out
  games with no GPU composite: the DPU's LUTDMA engine loads the DSPP inverse gamma and 17^3
  gamut, exposed as CRTC `DEGAMMA_LUT` (256) and `DPU_3D_LUT`; 1196/1197 name the engine's
  `lutdma` register range in sm8750.dtsi. Trap: alone, a change in whether the CRTC needs a DSPP
  is a modeset, which froze the RP6 panel (1198 keeps the DSPPs instead). Source: armada
  0068-0070, verbatim (sm8550 1121-1123's twins).
- **1198** A colour change (Night Light, HDR on or off) is no modeset on a lit panel: where the
  DSPP LUT blocks are driven, an enabled CRTC keeps its DSPPs. Needs: 1195. Trap: DSPPs go to
  whoever lights first; a CRTC lit without one refuses colour until a modeset frees a pair.
  Source: ours (sm8550 1124's twin).
- **1199** With a DP dock lit next to the panel, a running plane keeps its SSPP instead of
  re-binding to a lower free pipe, which left the panel static until a modeset on the Thor.
  Trap: a plane whose current pipe no longer fits (scaling, YUV, rotation) is still moved.
  Source: ours (sm8550 1130's twin).

### Haptics

- **1129** A gain update queued just before sleep no longer runs into resume: haptics suspend
  cancels the set-gain work with the playback and stop work. Needs: ROCKNIX 1004. Source: the
  suspend hunk of armada 1003 (ROCKNIX 1004 already carries the rest of it).

## Edits to synced files

The local delta `kernel/sm8750/sync-keep` restores after each make sync.

- `kernel/sm8750/dts/qcom/cq8725s-ayn-common.dtsi`: volume up is no wake source, so a press in
  a bag no longer wakes the device (as on sm8550).
- `kernel/sm8750/patches/30-sm8750/0517-usb-typec-mux-dont-swallow-EPROBE_DEFER.patch`: armada's
  7.2.x port (zero-initialised typec switch/mux match arrays; 7.2.10 has the EPROBE_DEFER half).
- Deleted: 20-version/9999 (perf rust target, perf not built), 20-version/0011 adc-tm5,
  30-sm8750/0050 gxclkctl and 30-sm8750/0055 aw99706 (all in 7.2.10), 30-sm8750/0504 IPCC
  IRQF_NO_SUSPEND removal (kernel/common 1095 keeps the doorbell live in s2idle instead),
  30-sm8750/0509 ucsi clear USB role (kernel/common 1096 is the same change), the Konkr Pocket FIT
  Elite dts qcom/sm8750-konkr-pf-elite.dts (no board).

## Not taken

- A simple-battery node in the Odin 3 dts: pmic-glink reports the gauge's own values.
- A forced GX collapse in a8xx_recover: 7.2's a6xx_gmu_gxpd_put already collapses GX on recovery.

## Retired numbers

None.
