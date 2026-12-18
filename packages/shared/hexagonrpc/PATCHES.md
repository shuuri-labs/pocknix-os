# hexagonrpc patches

What this package carries and why, one entry per patch. How each patch works is in its header.

## Base

upstream `v0.5.0` (435ed1c, 2026-08-13)

Upstream's systemd units are not installed: they restart the listener, and the ADSP sensors PD
cannot attach twice in one boot. pocknix-gyro starts hexagonrpcd once per boot.

Last rebased: 2026-12-16 (v0.5.0).

## Carried

- **0001** The ADSP sensors PD stalls on newer firmware: it asks for Android properties through
  an sns_registry interface, and finds `sns_reg_version` beside the registry. Applies: refreshed
  on v0.5.0 (the original needed fuzz). Source: armada 0006 (suckbluefrog). Drop: upstream merges
  sensors PD support.
- **0002** The sensors PD cannot update its registry: hexagonfs gains writable opens, writes and
  truncation. Source: armada 0007 (suckbluefrog), verbatim. Drop: with 0001.
- **0003** The sensors PD fails while writing calibration: fwrite, fsync, remove, truncate and
  rename callbacks, confined to the sensors persist tree, which is served whole. Source: armada
  0008 (suckbluefrog), verbatim. Drop: with 0001.
- **0004** Registry callbacks over 256 bytes, and methods 31 and up (ftruncate, rename), fail.
  Source: armada 0009 (suckbluefrog), verbatim. Drop: with 0001.
- **0005** An unanswered request keeps the ADSP from ever sleeping: the listener answers it with
  an error and keeps listening. Source: armada 0010 (kettlelinux), verbatim. Drop: upstream
  merges it.

## Not taken

- A patch exposing the whole persist sensors tree (PR #201): 0003 already serves it.

## Retired numbers

None.
