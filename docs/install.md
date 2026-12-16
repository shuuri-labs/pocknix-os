# Install pocknix-os

pocknix-os runs from a microSD card. Once it is up you can [move it to internal
storage](install-to-internal.md) for faster loading.

**You need** a microSD card: 64 GB works but fills up fast once games are installed, so 128 GB or
larger is recommended.

## 1. Flash the SD card

Grab the image for your device from the
[latest release](https://github.com/shuuri-labs/pocknix-os/releases/latest), decompress it
(`zstd -d`, 7-Zip, or let your flasher do it), and flash it to the microSD card (Balena Etcher,
`dd`, etc.).

## 2. Install the OpenABL bootloader

[OpenABL](https://github.com/OpenHandheldCollective/OpenABL) replaces the stock bootloader with one
that can boot Linux from the SD card or internal storage. It is **required** on every device except the Xiaomi Mi Pad 5 Pro, which boots from the stock
Xiaomi bootloader instead (see
[Xiaomi Mi Pad 5 Pro](#xiaomi-mi-pad-5-pro-stock-bootloader)). A
device already running pocknix on another bootloader gets it from Pocknix Tools (see
[Moving to OpenABL](#moving-to-openabl)).

The flashed SD card carries the install kit in its `openabl` folder, visible from Android when
the card is inserted.

1. Copy the `openabl` folder from the SD card to the root of Android's internal storage.
2. Open **Settings → Handheld Settings → Advanced → Run Script as Root**, go into the `openabl`
   folder you just copied, and run `backup_abl.sh` (saves your stock bootloader next to the
   scripts), then `flash_abl.sh`.
3. **(Recommended)** copy the `abl_a.img` / `abl_b.img` backups from that folder to somewhere off
   the device. Installing pocknix to internal storage later wipes Android's data, backups
   included, and they are the only way back to the factory bootloader (see
   [restoring the stock bootloader](install-to-internal.md#restoring-the-stock-bootloader)).

## 3. Boot pocknix

1. Hold **Volume −** while powering on to open the OpenABL menu. Volume keys move through the
   entries, the power key selects.
2. Set **Boot mode** to **Linux**, **Boot source** to **SD card** (or **Auto**, which tries
   internal storage first), and **Device model** to your device. The model is what tells Linux
   which device it runs on; without it the screen stays black.
3. Insert the flashed microSD and select **Start**.

The first boot into game mode can take a long while, especially from an SD card. Leave it be; it
will come up. Steam then asks for your language, time zone and Wi-Fi network, and restarts the
device once before the sign-in screen.

> [!IMPORTANT]
> **Then change the default password.** It is `pocknix` and publicly known: run `passwd` (and
> `sudo passwd root`) in a terminal. SSH is off by default.

### Newer RP5 / Flip 2 panels

Retroid Pocket 5 / Flip 2 units from 2026 batches (sold as 12 GB) have a different display panel
(Visionox). Nothing can tell the two panels apart before the screen driver runs, so on those units
pick the Visionox entry in **Device model**: **Retroid Pocket 5 Visionox** or **Retroid Pocket
Flip2 Visionox**. With the wrong one the screen stays black (you can hear Steam start); open the
menu again and change it.

### Xiaomi Mi Pad 5 Pro (stock bootloader)

The Mi Pad 5 Pro (elish) does not use OpenABL. Its stock ABL boots an Android boot image from
`boot_b`, and pocknix's root filesystem lives on the internal `linux` partition. Build the
images on an aarch64 Linux host:

```bash
SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" make kernel DEVICE=sm8250
SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" make build DEVICE=sm8250
SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" make android-image DEVICE=sm8250
```

That produces `pocknix-sm8250-elish-csot.boot.img` and `pocknix-sm8250-elish-boe.boot.img`
under `build/image/sm8250/`, plus one `pocknix-sm8250-root.img`. Flash the boot image matching
your panel and the root image over fastboot:

```bash
fastboot erase dtbo_b
fastboot flash linux build/image/sm8250/pocknix-sm8250-root.img
fastboot flash boot_b build/image/sm8250/pocknix-sm8250-elish-csot.boot.img
fastboot set_active b
fastboot reboot
```

Use `elish-boe.boot.img` for a BOE panel. The `linux` partition must already exist; its GPT
name is what the kernel cmdline pins (`root=PARTLABEL=linux`). `fastboot erase dtbo_b` is
required: the `_b` slot reads let bootloader merge `dtbo_b`, and with an Android overlay left
there the appended DTB conflicts with it (black screen); the bootloader does not use `dtbo_b`
on slot `a`. Verify the device is in bootloader fastboot (`fastboot getvar current-slot`
answers) rather than fastbootd, and treat a timed-out `reboot` with a completed flash as
written (long-press Power alone, do not reflash).
Kernel updates on the device rebuild the Android boot image and write it to `boot_b`
through the normal package update.

## Updating

Updates, kernel included, arrive through the pocknix package repo, with no reflashing. Any of:

- **Pocknix Control (recommended)**: Quick Access Menu → **Pocknix Control** → **Updater** →
  **Check for Updates** → **Install Updates**, without leaving game mode.
- **Pocknix Tools**: **System** → **Check**, then **Update now**, in game mode (its tile in your
  Steam library) or desktop mode.
- **Terminal**: `sudo pacman -Syu`, like any Arch system.

The Steam client updates itself separately and tells you when one is available. If an update goes
wrong, see [snapshots and rollback](snapshots.md).

### Moving to OpenABL

Updates only reach devices that run OpenABL. A device on another bootloader (the factory one, or
the ROCKNIX ABL older pocknix cards installed) stays on the last update it got, and Pocknix Tools
asks about it when it opens. Once it runs OpenABL it picks up the current updates. To move:

1. Plug the device in.
2. **Pocknix Tools → Advanced → Bootloader → Install** (or `sudo pocknix-update-abl` in a
   terminal). It backs up the current bootloader first.
3. Restart into the OpenABL menu: Tools offers it when the install finishes (or hold
   **Volume −** while it restarts). Check **Boot mode** is **Linux**, set **Boot source** and
   **Device model** to your device (Visionox units: the Visionox entry), then select **Start**.
   Skip this and the device looks dead: black screen, no network. Restart holding **Volume −**
   and set the model to recover.
