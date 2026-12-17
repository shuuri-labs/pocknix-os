# gamescope patches

What this package carries and why, one entry per patch. How each patch works is in its header.

## Base

Valve `3.17.1` (1058731, 2026-12-03)

Launch: logical landscape -W/-H, rotation autodetected from the primary plane (scanout on
sm8550 via kernel 0066, composite on sm8250); POCKNIX_PANEL_ROTATE_SHADER=1 forces
--force-composition-rotation for panels past the 1088-line rotator cap.

Last rebased: 2026-12-17 (0020-0026 gamma 2.2 HDR).

## Carried

### Input

- **0006** The gamepad cursor sprite no longer freezes when the cursor is driven through XTest.
  Source: ROCKNIX set.
- **0015** Android under Lepton gets real taps and swipes: a touch that goes down on an xdg-shell
  window passes through as wl_touch instead of Steam's pointer emulation, and keeps that mode
  until it lifts. X11 windows keep Steam's mode. Source: armada 0025, code verbatim, hunks
  re-anchored.

### Display and planes

- **0004** GAMESCOPE_FAKE_OUTPUT_MM sets a custom display physical size. Source: ROCKNIX set.
- **0012** A plane layout msm has no free hardware pipe for (test commit -ENODEV) counts as no fit
  instead of aborting. Source: sunshineinabox.
- **0013** The Steam overlay and MangoHud stay above the game: libliftoff sets a plane's mutable
  zpos from its layer, so msm's several primary planes (all zpos 0, else stacked by plane id)
  follow layer order. Source: ROCKNIX 0020 + 0022, verbatim.
- **0017** An EDID-less internal panel (every DSI board) gets a synthetic EDID built from its
  preferred mode (sRGB chromaticity, no HDR), so known-display profiles are looked up at all
  and Steam sees a display. Never committed to KMS. Trap: every internal panel's kernel modes
  at native size now become Steam's refresh list (was empty; 0018 does it for profiled panels
  too), so a panel with several modes (the Nova's 60 + 120) gets Steam refresh switching.
  Source: armada 0002, without its tests.
- **0018** Steam's default vibrance no longer oversaturates the OLED panels: known-display
  `matches()` also gets `connector`, `device_id` (`GAMESCOPE_INTERNAL_DEVICE_ID`, internal
  connectors only), `internal` and `has_edid`, so the BSPs' panel profiles (board id passed
  by pocknix-steam) give a panel its Display P3 colorimetry. Also fixes the CTA descriptor
  offset when an HDR block is inserted into the EDID. Needs: 0017. Source: armada 0003,
  without its tests.

### Upscaling and colour

- **0009** FSR resolves to SGSR on SDR RGB, since the Steam Deck client offers no SGSR entry.
  The `fsr_means_sgsr` convar (default on) restores plain FSR. Source: ours.
- **0011** The composite skips identity colour LUTs, the larger half of sm8250's every-frame
  composite (the shaper + 3D LUT taps). Steam's 0.5 gamut wideness counts as native where scanout
  cannot be colour managed (new `IBackend::SupportsScanoutColorManagement`), and a virtual white
  within 0.001 xy of the display's is no override. The `color_mgmt_skip_identity_luts` and
  `color_mgmt_native_gamut_without_plane_cm` convars (default on) turn each half off.
  Trap: a raw shaper/3D LUT override is never treated as identity. Source: ours.
- **0016** Night mode and the colour sliders reach directly scanned-out games at no GPU cost:
  on SDR gamma 2.2 output the shaper + 3D LUT go to the msm DPU's CRTC `DEGAMMA_LUT` +
  `DPU_3D_LUT` and the shader leaves them unbound; turning them on or off asks for a modeset
  (sm8550 1124 and sm8250 1126 keep the topology, so the kernel does no full one). Where the
  kernel lacks `DPU_3D_LUT` (an older kernel), a non-identity LUT composites instead of being
  dropped at scanout. It also makes the DRM backend report scanout colour management, so
  Steam's gamut wideness applies (0011's native override lifts). The `drm_output_luts` convar
  (default on) keeps it in the shader. Needs: 0011; sm8550 kernel 1121-1124 or sm8250 kernel 1125-1126. Trap: scanout
  colour management is reported per capability, not per frame, so with PQ output or an
  HDR/scRGB layer (output LUTs off) Steam's wideness reaches composited frames only; the
  degamma size (256) is hardcoded to match 1121. Source: armada 0017, without its armada 0004
  hunks (HDR output composite rule and its test); the deferred backend forwards the new hooks.
- **0019** A panel profiled with exact Display P3 primaries counts as wide gamut, so vibrance 0
  is accurate sRGB and Steam's 0.5 a mild boost (`BIsWideGamut` wanted red y < 0.320; P3 red
  is 0.320). Source: armada 0019, verbatim.
- **0020** An HDR game on a gamma 2.2 panel (every profiled OLED) no longer scans out raw PQ,
  which the panel shows washed out: with HDR output on and no plane colour management, any
  frame that is not one PQ layer to a PQ output composites, so the shader tone-maps it. Frames
  the DPU output LUTs carry (every layer SDR, e.g. Steam's UI over a running HDR game) still
  scan out. Needs: 0016. Source: armada 0004 plus the armada 0017 hunk 0016 left out, tests
  dropped.
- **0021** Steam's SDR content brightness slider works on a gamma 2.2 HDR panel: while the
  focused app wants HDR, SDR layers are scaled to the SDR white level against the panel peak
  instead of full panel white. Gated on the focused app, so plain SDR output keeps its range.
  Source: armada 0006, tests dropped, the dirty check merged with 0011's.
- **0022** A game is only offered the HDR surface formats whose VkFormat the surface under the
  layer really has, so it cannot pick one whose swapchain is then refused. Needs: 0023, or
  the 10-bit ABGR format games ask for is filtered out on msm. Source: armada 0005, tests
  dropped.
- **0023** An HDR game gets its 10-bit or float swapchain on msm: with
  `GAMESCOPE_EXPOSE_CLIENT_SAMPLEABLE_FORMATS=1` (pocknix-steam, on a board with
  `POCKNIX_PANEL_HDR_NITS`) gamescope offers clients every format it can sample, not only
  the ones a DPU plane scans out. Trap: gamescope reads the env, not the game. Source:
  armada 0007, tests dropped.
- **0024** The HDR tone mapper no longer turns a whole frame black: content brighter than its
  source peak (a 658-nit game on a 650-nit Thor or Odin 3) drove the BT.2390 spline past its
  domain, the LUTs went non-finite and every pixel mapped to black. Input is clamped to 0-1 and
  the spline skipped at its edge. Source: armada 0008, tests dropped.
- **0025** HDR highlights brighter than the panel roll off instead of clipping to white: with no
  tone-map atoms from the client, the source range comes from the game's HDR metadata (sanitised
  against 10000 nits), the display range from the connector, and the per-channel EETF is the
  default when the source peak exceeds the panel's. A client's atoms still win. Needs: 0024, or
  the EETF this turns on can black the frame. Source: armada 0010, tests dropped.
- **0026** A game that picks HDR and renders it wrong can be kept in SDR: with
  `GAMESCOPE_WSI_DISABLE_HDR=1` (Pocknix Control's per-game Disable HDR, via pocknix-game-launch)
  the layer hides the HDR surface formats from that process, which `DXVK_HDR=0` alone does not
  for a game asking Vulkan directly. The flag survives Steam rewriting
  `GAMESCOPE_LAYER_CLIENT_FLAGS`. Source: armada 0039, tests dropped.

### Steam focus

- **0014** An app whose only window is native Wayland (Lepton's Android container) leaves the
  launch spinner: mapped xdg-shell windows that carry an appid are reported in
  GAMESCOPE_FOCUSABLE_APPS/WINDOWS (id = top bit + xdg id, also published as
  GAMESCOPE_FOCUSED_WINDOW and honoured in GAMESCOPECTRL_BASELAYER_WINDOW).
  Source: armada 0024, verbatim.

## Not taken

- ROCKNIX 0008 --rotated-output-max-height: no such board yet.
- The revert of upstream e572411d (mangoapp frametimes): its early return skips
  `wlserver_app_presented()`, dropping the game's presentation feedback.
- armada 0018 (virtual white y recovered from x on ARM64): our Steam client sends both floats;
  the slider needs Steam's native colour temperature toggle off.

## Retired numbers

0001, 0005, 0007, 0008, 0010
