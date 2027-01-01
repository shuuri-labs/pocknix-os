# kernel/common patches

What this dir carries and why, one entry per patch. How each patch works is in its header.

## Base

Each SoC's kernel, after the SoC's own stack

Applied in number order on the stock kernel that `kernel/<soc>/kernel.conf` pins. A SoC leaves
a patch out by naming it in its optional `common-skip` file.

Last rebased: 2026-11-06 (s2idle stack 3).

## Carried

### UFS storage

- **1111** UFS management queries cannot deadlock clock scaling by waiting on a
  quiesced shared tagset while holding the scaling read lock. Applies: every SoC.
  Source: upstream 2327df6d2a29. Drop: when the pinned base includes the fix.
- **1187** UFS device management commands time out after their intended milliseconds, not 4x
  later (the value was used as jiffies). Applies: every SoC. Source: upstream ebf5cab0dd22.
  Drop: when the pinned base includes the fix.
- **1188** Prerequisite for 1189: drops a WARN_ONCE() that can never fire. Applies: every SoC.
  Source: upstream cd37a69c367b. Drop: with 1189-1193.
- **1189** Prerequisite for 1190-1193: one helper clears outstanding_reqs bits, no change on its
  own. Applies: every SoC. Source: upstream 22d14117ec18. Drop: with 1190-1193.
- **1190** A UFS command cleared during a LUN reset is no longer completed twice. Applies: every
  SoC. Source: upstream 6b9c1f49971e. Drop: when the pinned base includes the fix.
- **1191** A UFS command that times out during a power management operation is no longer
  released twice. Applies: every SoC. Source: upstream 3a7e551ae4bc. Drop: when the pinned base
  includes the fix.
- **1192** A UFS command that finishes as its timeout fires is no longer completed twice: the
  abort path that logs "cmd was completed, but without a notifying intr" is gone, so the SCSI
  error handler recovers it. Applies: every SoC. Source: upstream 7cfdfdd65579. Drop: when the
  pinned base includes the fix.
- **1193** Aborting a timed-out UFS device management command no longer drops a clock hold it
  never took, which drove the clock gating request count below zero. Applies: every SoC.
  Source: upstream eb2c4847a1cb. Drop: when the pinned base includes the fix.
- **1001** The UFS controller's interrupt no longer stays masked for good after a failed host reset.
  Source: jaewun (thor-suspend-fixes).
- **1007** A UFS link that fails to wake after a clock change reports the failure, so the clock
  change is rolled back instead of kept. Applies: every SoC (the RP5 boots from UFS too).
  Source: jaewun set.
- **1008** The UFS link no longer gets marked broken when hardware auto-hibern8 and clock gating
  both park it on idle. Applies: every SoC. Source: jaewun set.
- **1010** The UFS M-PHY stays powered while the link is only parked in hibern8, so it keeps its
  calibration. Applies: every SoC. Source: jaewun set.
- **1015** RX LINECFG is turned off after link startup, so a UFS device sending bad LineCfg in a
  power mode change cannot wedge the PHY. Applies: every SoC. Source: jaewun set.
- **1016** The UFS lane clock calls enable only the lane clocks, so shared clock counts can reach
  zero in low power. Source: mkp/scsi f07317a8d57f via armada 0533.
- **1017** A UFS device that declines an optional query is not logged as an error or retried.
  Source: mkp/scsi d1fa5cea5dcd via armada 0535.
- **1018** A UFS device that rejects the timestamp attribute stops getting it written on every boot
  and resume. Source: mkp/scsi 00eec343c730 via armada 0536.
- **1110** A failed UFS ICE resume no longer leaves its clocks enabled. Source: armada 0510.

### Suspend and wake

- **1006** The gamepad keeps working after resume and the next suspend no longer hangs: non-console
  qcom-geni UART interrupts are masked across suspend. Source: jaewun.
- **1011** qcom-geni serial ports power down in system sleep through forced suspend/resume in the
  system sleep callbacks. Needs: 1006 first. Source: torvalds d0cd9c8d0fd5 via armada 0534.
- **1019** SM8550 no longer wakes straight back up from s2idle: the tsens uplow wake interrupt is
  skipped. Applies: SM8550, gated by `qcom,sm8550`. Source: jaewun, rebased for 7.2's
  suspend-callback wake enable.
- **1023** Suspending a warm device no longer aborts or wakes at once: tsens lower-threshold
  interrupts are masked across suspend. Needs: 1019 (stacks on it). Source: armada 0204.
- **1046, 1047, 1053** Regulator rails take their sleep state in s2idle: rpmh suspend states with
  the PMIC5 bypass mode, the mem state applied in s2idle only for opted-in drivers.
  Applies: rails whose DT node sets a state-mem (opt-in). Source: armada PR #545 (thorch).
- **1052** A rail with no suspend config is logged at debug, not at every suspend.
  Source: armada PR #545 (thorch).
- **1080** Waking with the power button no longer puts the device straight back to sleep:
  pm8941-pwrkey drops the wake press and its release (the first event within 1 s of resume),
  as ACPI buttons do. Source: ours.
- **1095** A charger plugged in while the device sleeps starts charging: the IPCC doorbell stays
  live in s2idle and is masked (unlazy) only for suspend to RAM. Applies: the s2ram mask is gated
  to the `qcom,sm8550-ipcc` and `qcom,sm8750-ipcc` compatibles. Needs: the SoC dir without
  ROCKNIX's blanket IRQF_NO_SUSPEND removal (sm8550 deletes its 0502 in sync-keep). Trap: that
  removal is what stopped battmgr doorbells waking deep sleep; if s2idle self-wakes come back,
  suspect this first. Source: armada 0504, reworked from ROCKNIX f955f5b.
- **1096** Unplugging the charger while asleep no longer hard-hangs the SoC: ucsi clears the USB
  role for a partner without USB data, so the USB power island can drop. Applies: pmic_glink UCSI
  boards (sm8550); sm8250 runs qcom-pmic-typec. Source: Anze, via ROCKNIX SM8750 0509 and
  armada 0519.
- **1153** USB devices attached in host mode work across sleep: reinitialize xHCI when dwc3 was
  powered off. Applies: sm8550, sm8750; sm8250 with USB wakeup disabled. Source: Joonhoe Kim,
  lore `20261125181116.121-1-26rote@gmail.com`. Drop: once in base.
- **1154** Plugging or unplugging USB-C in sleep no longer resets the SoC: the VBUS override
  update waits for the glue to resume. Applies: sm8550, sm8750 (dwc3-qcom glue). Source:
  Vladyslav Tymoshchuk, lore `20261022224220.480-1-tvlad744@gmail.com`. Drop: once in base.
- **1099** smp2p resets its inbound state only after a remote restart, so the ADSP ready and
  handover bits are no longer replayed on every notification. Source: armada 0569.
- **1135** Each CPU cluster drops to its lowest frequency for sleep instead of keeping the
  last one, so spurious wakes in s2idle run cheap. Source: Neil Armstrong (Linaro), carried in
  Valve's Steam Frame kernel as a1190a326d84; not upstream. Drop: if upstream takes it.
- **1147** `dwc3-qcom-legacy` no longer re-enables its clocks and 2.5 GB/s sleep-set DDR vote on
  system resume when it was already runtime-suspended. Applies: legacy dwc3-qcom glue (sm8250);
  inert on sm8550's flattened dwc3-qcom. Source: ours.

### Audio across sleep

- **1101-1106** The LPASS WSA, VA, TX and RX macros hand their clocks to the PM clock framework,
  so a runtime suspend drops their votes. Source: Ajay Kumar Nandam's series, queued for 7.3, via
  armada 0557-0562. Drop: at a 7.3 base.
- **1140-1144** The LPASS RX, TX, VA and WSA macros prepare/unprepare their clocks directly in
  runtime PM and force runtime suspend across system sleep, dropping the `PM_CLK` dependency (which
  never called `clk_unprepare()`, leaving ADSP LPASS core votes held on SM8250). Needs: 1101-1106.
  Source: Ajay Kumar Nandam's LKML v1 series "ASoC: codecs: lpass-macro: manage clocks in runtime
  PM", 2026-09-28, verbatim. Trap: they rewrite what 1101-1106 add, so dropping 1101-1106 at a
  7.3 base means rebasing these in the same change. Drop: at a kernel base that carries them.
- **1145** `q6afe` LPASS core HW clock vote responses no longer lose the returned `client_handle`,
  fixing `-EINVAL` / error 1 on every unvote. Applies: q6afe boards (sm8250); inert on sm8550,
  which votes through q6prm. Source: mainline commit `f3c7bee984aa` (Val Packett), verbatim.
  Drop: at a kernel base that carries it.
- **1146** `q6afe_unvote_lpass_core_hw()` waits for the APR devote response instead of leaving
  `0x100f6` logged as an unknown command. Applies: as 1145. Needs: 1145. Source: ours.
- **1108** SoundWire masters that support clock stop runtime-suspend across system sleep; a bus
  without it (the sm8250 WSA881x speaker bus) is left alone so the speakers play after wake.
  Trap: sm8250's `99-wcd938x-nosleep.rules` pins the headphone codec active for jack detection,
  so the LPASS pinctrl clocks drop in sleep only with sm8250 1150. Source: armada 0564 (with
  PR #759).
- **1109** A SoundWire slave that never finishes the clock-stop handshake (the PMIC haptics port
  0217:f002) is skipped, so it no longer stalls the bus on wake (heard as a speaker pop).
  Needs: 1108 to matter. Source: armada 0570.

### PCIe and wifi

- **1045** SM8550 suspend no longer wedges: the PCIe L2/L3-ready poll is skipped, since PARF_LTSSM
  is unreadable after PME_Turn_Off there. Applies: SM8550 only, gated by `qcom,pcie-sm8550`.
  Source: armada 0512.
- **1048** PCIe keeps a suspend OPP as its memory floor in s2idle. Applies: does nothing without a
  DT suspend OPP, which no SoC dtsi marks since sm8550 retired 1049. Source: armada 0513.
- **1054** The PCIe host can power down in s2idle: only endpoints veto D3cold.
  Applies: every SoC (the sm8250 pcie-qcom path reaches the same D3cold check). Source: armada 0522.
- **1060, 1061** Wifi comes up: pcie-qcom's BDF-to-SID table and the OF devlink parser read the
  five-cell iommu-map that 7.2.6 moved the sm8550 and sm8250 dtsi PCIe nodes to (with four, the
  wifi chip's DMA was unmapped and MHI never came up). Still needed at 7.2.10.
  Source: armada 0514/0514a.
- **1024** The ath12k scan timeout runs as wiphy delayed work. Applies: ath12k SoCs only; sm8250
  does not build ath12k. Source: LKML v4 via armada 1021.
- **1136** Wifi bring-up no longer sits out a 3 s regulatory timeout when the firmware's country
  event repeats the boot country and is dropped. Applies: ath12k SoCs only. Source: upstream
  f2576dc0f894. Drop: when the pinned base includes it.
- **1137** A dozing wifi station wakes for the AP's DTIM beacons instead of every fifth beacon,
  so held traffic is not up to 500 ms late. Applies: ath12k chips with station power save.
  Source: upstream af50baccaa5f (7.3). Drop: at the 7.3 bump.
- **1138** Wifi power save reaches the firmware, so the radio dozes between beacons instead of
  staying awake while `iw` reports it on. Applies: ath12k chips with station power save (WCN7850,
  WCN7860). Needs: 1137, or a dozing station follows the 500 ms listen interval. Trap: upstream
  reverted its own fix for this (4b66d18918f8, revert a7716c9d922d) over a WCN7850 throughput
  collapse; A/B throughput with power save on and off at every ath12k or firmware bump.
  Source: Valve e7d3595a791b, without its printk. Drop: when upstream sends power save from
  vif_cfg_changed.
- **1139** Wifi no longer stalls 3 s on every station stats request after the AP changes the
  link's channel width: a vdev restart is not counted as another started vdev. Applies: ath12k
  SoCs only. Source: ath-next 07bef03ac183, rebased onto 7.2.10. Drop: when the pinned base
  includes it.

### Video decode (iris)

- **1029** iris caches the work mode it picks, so clock and buffer sizing see the stage in use.
  Source: LKML v9 by Sachin Kumar Garg, via armada PR #752.
- **1030, 1031** Remote Play no longer goes green after Steam restarts the decoder: the H.264 POC
  type the firmware reported is sent back, and the AV1 tier setter no longer overwrites the HEVC
  tier, so the firmware stops raising the same source change. Applies: gen2 only (sm8250 runs
  gen1). Source: armada PR #718 (diogotr7), verbatim.
- **1032** The gen2 VSP clock estimate counts CABAC cost, so high bitrate streams get a clock that
  keeps up. Applies: gen2 only. Trap: it sets `mb_cycles_vsp` in the sm8550 and qcs8300 platform
  headers only, so a new gen2 platform header needs its own or its VSP clock estimate drops the
  per-macroblock term. Source: armada PR #752 (virtudude), verbatim.
- **1033** Decode order is opt-in through the gen2 DISPLAY_DELAY controls. Applies: shared code,
  inert on gen1 (its cap table has no DISPLAY_DELAY entries). Source: armada PR #752 (virtudude),
  verbatim.
- **1034** A session asking for decode order runs in stage 1. Applies: as 1033.
  Source: armada PR #752 (virtudude), verbatim.
- **1035** A session asking for decode order runs at the top video clock. Applies: as 1033.
  Source: armada PR #752 (virtudude), verbatim.
- **1036** Decoder power rescales only on a bitstream queue. Applies: gen1 and gen2.
  Source: armada PR #752 (virtudude), verbatim.
- **1037** Game streams decode with low latency by default: decoder sessions up to the macroblock
  count of 4096x2160 run in stage 1 at the top video clock; `qcom_iris.low_latency=0` restores the
  computed clock and stage 2. Applies: gen1 and gen2 (the RP5 Remote Play freeze once blamed on it
  was Steam's frame-0 restart loop, which 1089 removes). Source: armada PR #752 (virtudude),
  verbatim.
- **1038** Steam's arm64 Remote Play client no longer restarts the decoder every frame: a
  resolution change's empty LAST buffer is no longer also flagged ERROR. Applies: gen2 only.
  Source: kettlelinux 1370 by gennro, via armada PR #752.
- **1087** Steam Remote Play no longer runs the RP5 out of memory and resets it: the input internal
  buffers go back to the firmware when the input queue stops before capture is set up (each
  restart kept the old set and allocated a new one, ~64 MB at 1728x1080). Applies: gen1 (sm8250);
  gen2 unchanged. Source: ours.
- **1088** Remote Play on gen1 no longer stays green: capture setup waits for the first source
  change and finishes from a work item. Applies: gen1 (sm8250); gen2 unchanged. Source: ours.
- **1089** HEVC Remote Play no longer falls back to H.264 on gen1, and H.264 streams no longer
  start frozen: a decoded frame stamped 0 comes back stamped 1 us, since Steam's arm64 client reads
  timestamp 0 as a failed decode and restarts without a keyframe, which gen1 cannot resume from.
  Applies: gen1 (sm8250); gen2 unchanged. Source: ours. Drop: once Steam stops treating 0 as a
  failure.

### GPU and display

- **1066** gamescope no longer paces ~65 fps at a 60 cap on command-mode panels: DPU vblank
  timestamps come from the tear check counter. Applies: command-mode panels; a no-op on video
  mode. Source: armada 0078, verbatim.
- **1076** a6xx GMU messages no longer time out although the GMU answered: the HFI interrupt
  clears only the CM3 fault. Source: kettlelinux 1350, via armada 0620.
- **1077** A GMU timeout in GPU recovery that meets a page fault no longer freezes the display
  until a reboot: the GMU wait for a fault devcoredump is bounded. Source: kettlelinux 1351, via
  armada 0621.
- **1078** The HFI interrupt is masked before the GMU boots, so a late delivery after resume
  cannot race the GMU's first requests. Source: armada 0622.
- **1131** Games hitch less while loading or streaming assets: GPU buffers are backed by
  transparent huge pages through a dedicated tmpfs mount (`msm.transparent_hugepage`, default on;
  dmesg says "Using Transparent Hugepage"). Source: upstream bbe4401e118c. Drop: at a 7.4 base.
- **1132** Memory pressure no longer freezes a game while reclaim waits for GPU buffers still in
  use: the `msm.eviction_can_block` modparam (0600). Trap: upstream keeps blocking on by default;
  pocknix-bsp-common's tmpfiles rule turns it off at boot, keep that rule when this drops.
  Source: upstream 8eeca96ad138. Drop: at a 7.4 base.
- **1133** Unwinding a failed GPU VM lock no longer reads a freed vm_bo. Source: upstream
  81878aa1a2f5. Drop: at a base that carries it (7.4, or a 7.2.y stable pick).
- **1134** The GMU no longer under-votes the MX rail: its ARC vote matches the rounded-up GX
  corner. Source: upstream 128a0edde507. Drop: at a base that carries it (7.4, or a 7.2.y
  stable pick).

### Battery

- **1082, 1083** Steam shows a time remaining and UPower an energy level on SM8350-class firmware
  (SM8550 included): the charge unit is set to mAh so CHARGE_FULL* stop returning ENODATA, and
  BATT_CHG_COUNTER (the remaining charge there) is also exposed as CHARGE_NOW. Applies: battmgr
  boards; sm8250 builds battmgr but runs qcom_fg. Source: Jan-Michael Brummer's LKML v1 series
  "report charge levels on SM8350-class firmware", 2026-08-29, verbatim. Drop: at a kernel base
  that carries them; swap for a v2 if one is posted.

### Fan

- **1100** The fan can keep running while the device charges asleep: pwm-fan's opt-in
  `pwm1_sleep_charging` (0-255, 0 = off) holds that speed in s2idle on external power and follows
  plug and unplug. Applies: s2idle only; pocknix-fancontrol writes it. Source: armada 0532.

### FEX (x86 emulation)

- **1062** The kernel emulates unaligned atomics for FEX, which opts in per thread via
  PR_ARM64_SET_UNALIGN_ATOMIC. Needs: the SoC dir's 0504. Source: Billy Laws' LKML RFC v2 as
  ported to 7.2.3 by armada 0505.
- **1067** A 128-bit atomic load on a read-only page no longer oopses the kernel and kills the
  emulated process: its store-exclusive gets a fault entry. Needs: 1062. Source: armada 0505a.

### Host tools

- **1128** `make kernel` on a device whose linux-api-headers are newer than the pinned source no
  longer dies building host tools: the tools' `linux/types.h` carries the `__s128`/`__u128`
  typedefs the uapi header has, so aarch64's `<asm/sigcontext.h>` finds the type. Applies: every
  SoC, a cross build never needed it. Trap: the include path shadows the system's
  `linux/types.h`, so the type is missing rather than the header being too old.
  Source: torvalds 10a47fb67340. Drop: at a 7.3 base.

## Not taken

- ath12k "stop a running station vdev before starting it again" (ath-next posting 2026-11-11):
  only fires when a station with EHT off joins a 320 MHz EHT AP, and it reorders firmware vdev
  start/stop.

## Retired numbers

- **1107** Superseded by upstream LPASS macro runtime PM clock handling.
- **1194** SoundWire's attach interrupt is cleared before the handler reads the slave status; a
  device that attaches meanwhile no longer has its interrupt cleared unseen (invisible on the
  bus until the next restart). Applies: every SoC with qcom soundwire. Source: armada 0115
  (PR armada-os/armada#1293).
