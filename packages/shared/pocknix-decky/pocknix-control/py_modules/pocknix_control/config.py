from .led import led_config
from .modes import fan_mode, lavd_mode
from .steam import installed_games
from .system import run_cmd
from .tiles import plain_tiles
from .turnip import mesa_versions
from .tweaks import fex_profile_labels, load_fex_contract, load_tweaks


def prime_core():
    # "" hides Fastest Core First: no standout core, or a pocknix-bsp-common without the lookup.
    proc = run_cmd(["/bin/sh", "-c", ". /usr/lib/pocknix/cores.sh && pocknix_prime_core"])
    out = (proc.stdout or "").strip() if proc and proc.returncode == 0 else ""
    return out if out.isdigit() else ""


def hdr_panel():
    # Same reading as pocknix-steam: a board with POCKNIX_PANEL_HDR_NITS gets HDR games.
    proc = run_cmd(["/bin/sh", "-c", 'for f in /usr/lib/pocknix/device.conf /etc/pocknix/device.conf; do '
                    '[ -r "$f" ] && . "$f"; done; printf %s "${POCKNIX_PANEL_HDR_NITS:-0}"'])
    out = (proc.stdout or "").strip() if proc and proc.returncode == 0 else ""
    return out.isdigit() and int(out) > 0


def build_config():
    fex_contract = load_fex_contract()
    return {
        "fanMode": fan_mode(),
        "lavdMode": lavd_mode(),
        "tweaks": load_tweaks(),
        "fexProfiles": fex_profile_labels(fex_contract),
        "mesaVersions": mesa_versions(),
        "installedGames": installed_games(),
        "led": led_config(),
        "primeCore": prime_core(),
        "hdr": hdr_panel(),
        "plainTiles": plain_tiles(),
    }
