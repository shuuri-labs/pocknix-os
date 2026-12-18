# libssc patches

What this package carries and why, one entry per patch. How each patch works is in its header.

## Base

upstream `v0.4.4` (0cf77b9, 2026-06-27), Arch's build

It shadows the base by repo order.

Last rebased: 2026-12-16 (v0.4.4).

## Carried

- **0001** Gyro reports at 20 Hz or less on some IMUs: clients can set the sample rate before
  opening a sensor. Source: armada 0002 (suckbluefrog), verbatim. Drop: upstream adds a rate
  setter.
- **0002** Every sensor open and close leaks a client reference. Source: armada 0003, verbatim.
  Drop: upstream fixes the leak.
- **0003** An open the SSC never confirms waits forever, and a failed enable can use a freed task:
  opens get a deadline and finish through one path. Source: armada 0004, verbatim. Drop: upstream
  fixes the open path.
- **0004** A failed close can log freed memory. Source: armada 0005, verbatim. Drop: upstream
  fixes the close path.

## Not taken

None.

## Retired numbers

None.
