# inputplumber patches

What this package carries and why, one entry per patch. How each patch works is in its header.

## Base

upstream `v0.86.1` (0b3e1f2, 2026-12-16), pinned upstream Rust 1.99.0

Rust is pinned because the locked base has no rust. The whole package returns to the upstream
prebuilt release once a release carries Qualcomm SSC support (InputPlumber PR #590).

Last rebased: 2026-12-16 (v0.86.1).

## Carried

### Every pad

- **0001** Rumble stops working after Steam swaps the virtual controller (one-slot pads such as
  RSInput): source effects are reset when targets are replaced or suspended. Source: armada 0002,
  verbatim. Drop: upstream fixes the stale effect slots.
- **0006** Gyro turns the wrong way left and right on the Deck targets while pitch and roll are
  right: both Deck targets wrote accel y and yaw negated, a mirror image, so one rotation always
  comes out backwards. The canonical vector now goes straight into the Deck slots (the yaw/roll
  order is kept), and the Deck source driver drops its matching negation so a real Deck still
  passes through 1:1. Trap: the sm8550 BSP `mount_matrix` assumes this straight-through target;
  when dropping, re-check flat +Z and all three axes on hardware (if upstream keeps the
  inversion, the matrix's y row becomes `[-1, 0, 0]`). Source: pocknix, diagnosed by FrontMage on
  an Odin 2 Mini (#230); upstream report ShadowBlip/InputPlumber#844. Drop: upstream fixes #844.

### Gyro (Qualcomm SSC)

- **0002** No gyro or accelerometer on Snapdragon handhelds whose IMU sits behind the ADSP: a
  FastRPC source reads the SSC through libssc, only with `INPUTPLUMBER_FASTRPC=1`. Applies: rebased
  by hand on 0.86; the FastRPC node watch moved to the udev monitor, FastRPC nodes are never
  hidden (hexagonrpcd holds them), and Cargo.lock gains libloading. Source: armada 0005 (InputPlumber
  PR #590 plus armada's fixes). Drop: an upstream release carries #590.
- **0003** Gyro drifts at rest (Steam never corrects the Deck targets): bias is learned while the
  device holds still, per `config.imu.gyro_auto_calibration`. Needs: 0002. Source: armada 0006,
  verbatim. Drop: with 0002.
- **0004** The ADSP never sleeps in suspend while a sensor is open: HookSleep and HookWake suspend
  and resume source devices, and `SUSPEND_TARGET_DEVICES_ON_SLEEP=0` keeps the targets. Needs:
  0001, 0002. Trap: only runs when something calls HookSleep. Source: armada 0008, verbatim. Drop:
  with 0002.
- **0005** Some units report their IMU rotated from the board's matrix:
  `INPUTPLUMBER_SSC_MOUNT_CORRECTION` rotates the SSC axes first. Needs: 0002. Source: armada 0009,
  verbatim. Drop: with 0002.

## Not taken

- armada 0001 (raw gamepad sharing) and 0004 (KONKR Pocket FIT buttons): not gyro, not our boards.
- armada 0007 (per-board SSC device configs): our IMU source lives in the BSP family config.

## Retired numbers

None.
