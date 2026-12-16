#!/usr/bin/env bash
# build-android-image.sh — build stock-ABL deliverables for boards whose board config sets
# POCKNIX_BOOT_STYLE=android (Xiaomi Mi Pad 5 Pro): one Android boot image per panel variant
# for boot_b, plus a btrfs root filesystem image for the internal linux partition.
# Root boots by PARTLABEL from the boot image cmdline; no OpenABL and no initramfs are used.
# Prereqs: `sudo make build` + `make kernel`. Run as root (loop + mount).

source "$(dirname "$0")/lib.sh"
need_linux
need_root android-image
for t in losetup mkfs.btrfs btrfs rsync truncate du python3; do need_tool "$t"; done

KOUT="${KERNEL_BUILD_DIR}/out"
BSP_BOARDS="${DEVICE_DIR}/packages/${DEVICE_BSP_PKG}/boards"
ROOT_IMG="${IMAGE_DIR}/pocknix-${SOC}-root.img"
BOOTIMG_SCRIPT="${POCKNIX_ROOT}/packages/shared/pocknix-bsp-common/pocknix-android-bootimg"

[ -d "${ROOTFS_DIR}" ] || die "no rootfs at ${ROOTFS_DIR} — run 'sudo make build' first"
[ -f "${KOUT}/Image" ] || die "no kernel Image at ${KOUT} — run 'make kernel' first"
[ -f "${BOOTIMG_SCRIPT}" ] || die "missing ${BOOTIMG_SCRIPT}"

LOOP=""; MNT=""
cleanup() {
  [ -n "${MNT}" ] && mountpoint -q "${MNT}" && umount -R "${MNT}" 2>/dev/null || true
  [ -n "${MNT}" ] && rmdir "${MNT}" 2>/dev/null || true
  [ -n "${LOOP}" ] && losetup -d "${LOOP}" 2>/dev/null || true
}
trap cleanup EXIT

# `make build` may predate the kernel, so sync the modules and Image into the rootfs.
ensure_kernel_in_rootfs() {
  if [ -f "${KOUT}/soc" ] && [ "$(cat "${KOUT}/soc")" != "${SOC}" ]; then
    die "${KOUT} was built for SOC=$(cat "${KOUT}/soc"), not ${SOC} — run 'make kernel DEVICE=${DEVICE}' first"
  fi
  if [ -d "${KOUT}/modroot/lib/modules" ]; then
    local kver; kver="$(cat "${KOUT}/kernelrelease" 2>/dev/null)"
    log "syncing pocknix modules (${kver}) into rootfs + removing generic kernel"
    chroot "${ROOTFS_DIR}" pacman -Rdd --noconfirm linux-aarch64 2>/dev/null || true
    rsync -a --chown=root:root "${KOUT}/modroot/lib/modules/" "${ROOTFS_DIR}/usr/lib/modules/"
    install -m644 "${KOUT}/Image" "${ROOTFS_DIR}/boot/Image"
    mkdir -p "${ROOTFS_DIR}/boot/dtbs"; rm -f "${ROOTFS_DIR}"/boot/dtbs/*.dtb
    install -m644 "${KOUT}/dtbs/"*.dtb "${ROOTFS_DIR}/boot/dtbs/"
    [ -n "${kver}" ] && chroot "${ROOTFS_DIR}" depmod "${kver}" 2>/dev/null || true
  else
    warn "no kernel modules in ${KOUT} — rootfs may lack matching modules"
  fi
}

stage_boards() {
  local t r f
  t="$(mktemp -d)"; r="$(mktemp -d)"
  BOOTLOADER="$(profile_get "${DEVICE_DIR}" BOOTLOADER)" \
  SD_FAT_LABEL="$(profile_get "${DEVICE_DIR}" SD_FAT_LABEL)" \
  ROOT_LABEL="$(profile_get "${DEVICE_DIR}" ROOT_LABEL)" \
    "${POCKNIX_ROOT}/scripts/render-bsp.sh" "${BSP_BOARDS}" "${r}" || return 1
  for f in "${BSP_BOARDS}"/*.conf "${r}"/*.conf; do
    sed -e "s|/usr/lib/pocknix/boards/|${t}/|g" -e "s|/proc/device-tree/model|${t}/model|g" \
      "${f}" > "${t}/${f##*/}"
  done
  rm -rf "${r}"
  printf '%s' "${t}"
}

firstboot_config() {
  local root="$1" rootdev="$2"
  log "configuring first boot (root login, fstab, sshd_config, network, hostname)"
  echo "root:${SD_ROOT_PASSWORD}" | chroot "${root}" chpasswd
  cat > "${root}/etc/fstab" <<FSTAB
# pocknix-os (elish): shell writes no subvol; rollback switches roots via the btrfs default subvol.
${rootdev}  /                  btrfs  rw,noatime,compress=zstd:1                       0 0
${rootdev}  /home              btrfs  rw,noatime,compress=zstd:1,subvol=@home          0 0
${rootdev}  /.snapshots        btrfs  rw,noatime,compress=zstd:1,subvol=@snapshots     0 0
${rootdev}  /var/cache/pacman  btrfs  rw,noatime,compress=zstd:1,subvol=@pacman-cache  0 0
${rootdev}  /var/log           btrfs  rw,noatime,compress=zstd:1,subvol=@var-log       0 0
FSTAB
  echo "pocknix" > "${root}/etc/hostname"
  chroot "${root}" ln -sfn "/usr/share/zoneinfo/${SD_TIMEZONE:-UTC}" /etc/localtime

  if [ -d "${POCKNIX_ROOT}/overlay" ]; then
    rsync -a --chown=root:root "${POCKNIX_ROOT}/overlay/" "${root}/"
    chmod +x "${root}/usr/local/bin/pocknix-diag" \
             "${root}/usr/local/bin/pocknix-expand-root" \
             "${root}/usr/local/bin/pocknix-volumed" 2>/dev/null || true
  fi

  chroot "${root}" useradd -m -u 1001 -U -s /bin/bash -G video,render,input,audio,seat,wheel deck 2>/dev/null || true
  echo "deck:${SD_DECK_PASSWORD:-${SD_ROOT_PASSWORD}}" | chroot "${root}" chpasswd
  chroot "${root}" userdel -r alarm 2>/dev/null || true
  for d in Desktop Documents Downloads Music Pictures Videos; do
    mkdir -p "${root}/home/deck/${d}"
  done
  chroot "${root}" cp -n /etc/skel/.bash_profile /etc/skel/.bashrc /home/deck/ 2>/dev/null || true
  chroot "${root}" chown -R deck:deck /home/deck
  [ -x "${root}/home/deck/.local/share/Steam/steamrtarm64/steam" ] \
    || die "Steam client not pre-extracted in the rootfs — run 'sudo make build' first."
  [ -x "${root}/usr/lib/pocknix/pocknix-oobe-marker" ] \
    || die "pocknix-oobe-marker missing from the rootfs: rebuild pocknix-steamos-shim."
  : > "${root}/etc/steamos-oobe-image"
  chroot "${root}" systemctl enable pocknix-oobe-marker.service >/dev/null \
    || die "could not enable pocknix-oobe-marker.service"
  chroot "${root}" systemctl --global enable pipewire.socket pipewire-pulse.socket wireplumber.service 2>/dev/null || true
  chroot "${root}" systemctl enable pocknix-fex-binfmt.service pocknix-volumed.service 2>/dev/null || true
  chroot "${root}" systemctl enable pocknix-decky-sync.service pocknix-decky-loader.service 2>/dev/null || true

  install -d -m 755 "${root}/etc/iwd"
  {
    echo "[General]"
    [ -n "${SD_WIFI_COUNTRY}" ] && echo "Country=${SD_WIFI_COUNTRY}"
    echo "EnableNetworkConfiguration=false"
  } > "${root}/etc/iwd/main.conf"
  ln -sf /run/systemd/resolve/stub-resolv.conf "${root}/etc/resolv.conf"
  chroot "${root}" systemctl disable systemd-networkd.service systemd-networkd.socket \
        systemd-networkd-wait-online.service \
        systemd-networkd-varlink.socket systemd-networkd-resolve-hook.socket \
        systemd-networkd-varlink-metrics.socket >/dev/null 2>&1 || true

  if [ -n "${SD_WIFI_SSID}" ]; then
    [ -n "${SD_WIFI_PSK}" ] || die "SD_WIFI_SSID is set but SD_WIFI_PSK is empty"
    install -d -m 700 "${root}/etc/NetworkManager/system-connections"
    cat > "${root}/etc/NetworkManager/system-connections/${SD_WIFI_SSID}.nmconnection" <<NMC
[connection]
id=${SD_WIFI_SSID}
type=wifi
autoconnect=true

[wifi]
mode=infrastructure
ssid=${SD_WIFI_SSID}

[wifi-security]
key-mgmt=wpa-psk
psk=${SD_WIFI_PSK}

[ipv4]
method=auto

[ipv6]
method=auto
NMC
    chmod 600 "${root}/etc/NetworkManager/system-connections/${SD_WIFI_SSID}.nmconnection"
    install -d -m 700 "${root}/var/lib/iwd"
    printf '[Security]\nPassphrase=%s\n' "${SD_WIFI_PSK}" > "${root}/var/lib/iwd/${SD_WIFI_SSID}.psk"
    chmod 600 "${root}/var/lib/iwd/${SD_WIFI_SSID}.psk"
    [ -z "${SD_WIFI_COUNTRY}" ] && warn "SD_WIFI_COUNTRY unset — world regdom; 5 GHz won't associate"
  fi

  chroot "${root}" systemctl enable iwd NetworkManager systemd-resolved seatd inputplumber \
        bluetooth upower udisks2 fstrim.timer \
        pocknix-diag.service pocknix-expand-root.service pocknix-session.service \
        >/dev/null 2>&1 || true
  if [ "${SD_SSH:-off}" = on ]; then
    warn "SD_SSH=on — this image accepts SSH logins with the baked-in password"
    chroot "${root}" systemctl enable sshd >/dev/null 2>&1 || true
  else
    for u in sshd.service sshd.socket; do
      chroot "${root}" systemctl disable "${u}" >/dev/null 2>&1 || true
    done
  fi
  chroot "${root}" systemctl --global enable pipewire.socket pipewire-pulse.socket wireplumber.service \
        pocknix-proton-prep.service >/dev/null 2>&1 || true
}

build_root_image() {
  local rootdev="$1" root_mib sv gate leaked free_kib
  root_mib=$(( $(du -sm "${ROOTFS_DIR}" | cut -f1) + SD_SLACK_MIB ))
  log "creating ${ROOT_IMG} (${root_mib} MiB btrfs)"
  mkdir -p "${IMAGE_DIR}"
  rm -f "${ROOT_IMG}"
  truncate -s "${root_mib}M" "${ROOT_IMG}"
  mkfs.btrfs -f -q -L "${ROOT_LABEL}" "${ROOT_IMG}"
  LOOP="$(losetup --show -f "${ROOT_IMG}")"
  MNT="$(mktemp -d)"
  mount -o compress=zstd:3 "${LOOP}" "${MNT}"
  for sv in @ @home @snapshots @pacman-cache @var-log; do
    btrfs subvolume create "${MNT}/${sv}" >/dev/null
  done
  btrfs subvolume set-default "$(btrfs inspect-internal rootid "${MNT}/@")" "${MNT}"
  umount "${MNT}"
  mount -o compress=zstd:3,subvol=@ "${LOOP}" "${MNT}"
  mkdir -p "${MNT}/home" "${MNT}/.snapshots" "${MNT}/var/cache/pacman" "${MNT}/var/log"
  for sv in @home:home @snapshots:.snapshots @pacman-cache:var/cache/pacman @var-log:var/log; do
    mount -o "compress=zstd:3,subvol=${sv%%:*}" "${LOOP}" "${MNT}/${sv#*:}"
  done
  rsync -aHAX --numeric-ids "${ROOTFS_DIR}/" "${MNT}/"
  rm -f "${MNT}/var/lib/pacman/sync/"*.db "${MNT}/var/lib/pacman/sync/"*.db.sig
  firstboot_config "${MNT}" "${rootdev}"
  for gate in "${MNT}" "${MNT}/var/log" "${MNT}/var/cache/pacman" "${MNT}/.snapshots"; do
    leaked="$(find "${gate}" -xdev \( -uid 1000 -o -gid 1000 \) -print -quit)"
    [ -z "${leaked}" ] || die "host-owned (uid/gid 1000) path leaked into the image: ${leaked#${MNT}}"
  done
  free_kib="$(df --output=avail -k "${MNT}" | tail -1 | tr -d ' ')"
  [ "${free_kib}" -ge $(( 128 * 1024 )) ] \
    || die "btrfs root has only $(( free_kib / 1024 )) MiB free after populate — raise SD_SLACK_MIB"
  sync
  umount -R "${MNT}"; rmdir "${MNT}"; MNT=""
  losetup -d "${LOOP}"; LOOP=""
}

main() {
  local boards b model model_dts dev style dtb rootdev part cmdline boot_out
  local rootdev="" boot_outs=()
  ensure_kernel_in_rootfs
  boards="$(stage_boards)" || die "render-bsp.sh failed for ${DEVICE}"
  [ -f "${ROOTFS_DIR}/usr/lib/pocknix/kernel-cmdline" ] \
    || die "rootfs lacks kernel-cmdline — is ${DEVICE_BSP_PKG} installed?"

  while read -r b model; do
    case "${b}" in ''|'#'*) continue ;; esac
    dev="$(env -i bash -c '. "$1" >/dev/null 2>&1; printf "%s" "${POCKNIX_DEVICE:-}"' sh "${boards}/${b}.conf")"
    style="$(env -i bash -c '. "$1" >/dev/null 2>&1; printf "%s" "${POCKNIX_BOOT_STYLE:-}"' sh "${boards}/${b}.conf")"
    [ "${style}" = android ] || continue
    dtb="$(env -i bash -c '. "$1" >/dev/null 2>&1; printf "%s" "${POCKNIX_DTB:-}"' sh "${boards}/${b}.conf")"
    part="$(env -i bash -c '. "$1" >/dev/null 2>&1; printf "%s" "${POCKNIX_BOOT_PARTITION:-}"' sh "${boards}/${b}.conf")"
    rootdev="$(env -i bash -c '. "$1" >/dev/null 2>&1; printf "%s" "${POCKNIX_BOOT_ROOT:-}"' sh "${boards}/${b}.conf")"
    [ -n "${dtb}" ] || die "board ${b} has no POCKNIX_DTB"
    [ -n "${rootdev}" ] || die "board ${b} has no POCKNIX_BOOT_ROOT"
    [ -n "${part}" ] || die "board ${b} has no POCKNIX_BOOT_PARTITION"
    [ -f "${KOUT}/dtbs/${dtb}" ] || die "dtb ${dtb} was not built in ${KOUT}/dtbs"
    model_dts="$(grep -rlF -- "model = \"${model}\";" "${KERNEL_DIR}/dts" | head -n 1)"
    [ -n "${model_dts}" ] || die "no dts under ${KERNEL_DIR}/dts declares model '${model}'"

    cmdline="$(cat "${ROOTFS_DIR}/usr/lib/pocknix/kernel-cmdline")"
    cmdline="$(sed -E "s|root=[^ ]*|root=${rootdev}|" <<<"${cmdline}")"
    case " ${cmdline} " in
      *" systemd.gpt_auto=no "*) ;;
      *) cmdline="${cmdline} systemd.gpt_auto=no" ;;
    esac
    boot_out="${IMAGE_DIR}/pocknix-${SOC}-${b}.boot.img"
    python3 "${BOOTIMG_SCRIPT}" --kernel "${KOUT}/Image" --dtb "${KOUT}/dtbs/${dtb}" \
      --cmdline "${cmdline}" --out "${boot_out}" || die "boot image failed for ${b}"
    ok "boot image: ${boot_out} (device ${dev}, dtb ${dtb}, partition ${part})"
    boot_outs+=("${boot_out}:${part}:${dev}")
  done < "${boards}/models"

  [ "${#boot_outs[@]}" -gt 0 ] || die "no board in ${DEVICE} sets POCKNIX_BOOT_STYLE=android"
  build_root_image "${rootdev}"
  ok "root image: ${ROOT_IMG}"

  echo
  log "Flash with fastboot (check the serial with 'fastboot devices' first):"
  echo "    fastboot erase dtbo_b"
  echo "    fastboot flash linux $(basename "${ROOT_IMG}")"
  echo "    fastboot flash boot_b $(basename "${boot_outs[0]%%:*}")"
  echo "    fastboot set_active b"
  if [ "${#boot_outs[@]}" -gt 1 ]; then
    log "choose the boot image matching the panel: $(for x in "${boot_outs[@]}"; do printf '%s ' "${x%%:*}"; done)"
  fi
  log "root password: ${SD_ROOT_PASSWORD}; deck password: ${SD_DECK_PASSWORD:-${SD_ROOT_PASSWORD}}"
}

main "$@"
