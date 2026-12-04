#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ITEM_DIR="$(dirname "$SCRIPT_DIR")"
PAYLOAD_DIR="$SCRIPT_DIR/payload"
EXECUTABLE_REL="MISERY/Binaries/Win64/MISERY-Win64-Shipping.exe"
MISERY_APPID="2119830"

GAME_PATH=""
UNINSTALL=0
LAUNCH=0
COMMAND=()

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS] [-- COMMAND...]

Options:
  -g, --game-path <path>   Path to the MISERY game folder
  -u, --uninstall          Remove MISERY Mod Hub (and UE4SS if installed by this script)
  -l, --launch             Run install/repair, log output, then launch COMMAND
  -h, --help               Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -g|--game-path)
            if [[ $# -lt 2 ]]; then
                echo "Error: $1 requires a path argument." >&2
                exit 1
            fi
            GAME_PATH="$2"
            shift 2
            ;;
        --game-path=*)
            GAME_PATH="${1#*=}"
            shift
            ;;
        -u|--uninstall)
            UNINSTALL=1
            shift
            ;;
        -l|--launch)
            LAUNCH=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --)
            shift
            COMMAND=("$@")
            break
            ;;
        *)
            if [[ "$LAUNCH" -eq 1 ]]; then
                COMMAND=("$@")
                break
            else
                echo "Unknown option: $1" >&2
                usage >&2
                exit 1
            fi
            ;;
    esac
done

test_game() {
    local path="${1:-}"
    [[ -n "$path" && -f "$path/$EXECUTABLE_REL" ]]
}

steam_roots() {
    local candidates=(
        "$HOME/.local/share/Steam"
        "$HOME/.steam/steam"
        "$HOME/.steam/root"
        "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"
        "$HOME/.var/app/com.valvesoftware.Steam/.steam/steam"
        "$HOME/snap/steam/common/.local/share/Steam"
    )
    local root
    for root in "${candidates[@]}"; do
        if [[ -d "$root" ]]; then
            printf '%s\n' "$root"
        fi
    done
}

find_game() {
    if [[ -n "$GAME_PATH" ]]; then
        if test_game "$GAME_PATH"; then
            printf '%s\n' "$GAME_PATH"
            return 0
        fi
        echo "Error: No MISERY install at $GAME_PATH" >&2
        return 1
    fi

    local steamapps sibling
    if steamapps="$(cd -- "$ITEM_DIR/../../../.." 2>/dev/null && pwd)"; then
        sibling="$steamapps/common/MISERY"
        if test_game "$sibling"; then
            printf '%s\n' "$sibling"
            return 0
        fi
    fi

    local root libraries lib_path candidate
    while IFS= read -r root; do
        candidate="$root/steamapps/common/MISERY"
        if test_game "$candidate"; then
            printf '%s\n' "$candidate"
            return 0
        fi
        libraries="$root/steamapps/libraryfolders.vdf"
        if [[ -f "$libraries" ]]; then
            while IFS= read -r lib_path; do
                lib_path="${lib_path//\\\\/\\}"
                lib_path="${lib_path//\\//}"
                candidate="$lib_path/steamapps/common/MISERY"
                if test_game "$candidate"; then
                    printf '%s\n' "$candidate"
                    return 0
                fi
            done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\([^"]*\)".*/\1/p' "$libraries")
        fi
    done < <(steam_roots)

    echo "Error: MISERY not found. Run again with --game-path \"<folder that contains MISERY>\"." >&2
    return 1
}

find_override_ue4ss() {
    local win64="$1"
    local override="$win64/override.txt"
    [[ -f "$override" ]] || return 0

    local target
    IFS= read -r target < "$override" || true
    target="${target//$'\r'/}"
    target="$(printf '%s' "$target" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    [[ -n "$target" ]] || return 0

    target="${target//\\//}"
    if [[ "$target" != /* ]]; then
        target="$(cd -- "$win64" && realpath -m -- "$target")"
    fi

    if [[ -f "$target/UE4SS.dll" ]]; then
        printf '%s\n' "$target"
    fi
}

get_ue4ss_version() {
    local folder="$1"
    local log="$folder/UE4SS.log"
    [[ -f "$log" ]] || return 0

    local line
    while IFS= read -r line; do
        line="${line//$'\r'/}"
        if [[ "$line" =~ UE4SS\ -\ v([0-9]+)\.([0-9]+)\.([0-9]+) ]]; then
            printf '%s.%s.%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}"
            return 0
        fi
    done < <(head -n 20 "$log")
}

version_major() {
    local ver="$1"
    printf '%s\n' "${ver%%.*}"
}

download_file() {
    local url="$1"
    local dest="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL -o "$dest" "$url"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "$dest" "$url"
    else
        echo "Error: Neither curl nor wget is installed; cannot download UE4SS." >&2
        return 1
    fi
}

get_ue4ss_source() {
    local bundled="$PAYLOAD_DIR/ue4ss"
    if [[ -d "$bundled" ]]; then
        printf '%s\n' "$bundled"
        return 0
    fi

    local pin_file="$PAYLOAD_DIR/ue4ss.json"
    if [[ ! -f "$pin_file" ]]; then
        echo "Error: Neither $bundled nor $pin_file was found." >&2
        return 1
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        echo "Error: python3 is required to parse $pin_file and configure UE4SS-settings.ini." >&2
        return 1
    fi
    if ! command -v unzip >/dev/null 2>&1; then
        echo "Error: unzip is required to extract the UE4SS archive." >&2
        return 1
    fi

    local url sha256
    url="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["url"])' "$pin_file")"
    sha256="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256"])' "$pin_file")"

    local tmp_base="${TMPDIR:-/tmp}"
    local folder="$tmp_base/MiseryModHub-ue4ss-${sha256:0:12}"
    local archive="${folder}.zip"

    echo "Downloading UE4SS from $url" >&2
    download_file "$url" "$archive"

    local digest
    digest="$(sha256sum "$archive" | awk '{print $1}')"
    if [[ "$digest" != "$sha256" ]]; then
        rm -f -- "$archive"
        echo "Error: UE4SS download does not match its checksum ($digest); try again later or install UE4SS 4.0.0 yourself." >&2
        return 1
    fi

    rm -rf -- "$folder"
    unzip -q -o "$archive" -d "$folder"
    rm -f -- "$archive"

    local ini="$folder/ue4ss/UE4SS-settings.ini"
    python3 - "$pin_file" "$ini" <<'PY'
import json, re, sys
pin_path, ini_path = sys.argv[1], sys.argv[2]
with open(pin_path, 'r', encoding='utf-8') as f:
    settings = json.load(f).get('settings', {})
with open(ini_path, 'r', encoding='utf-8') as f:
    text = f.read()
for name, value in settings.items():
    pattern = rf"(?m)^{re.escape(name)}[ \t]*=[^\r\n]*"
    text = re.sub(pattern, f"{name} = {value}", text)
with open(ini_path, 'w', encoding='utf-8') as f:
    f.write(text)
PY

    printf '%s\n' "$folder"
}

invoke_install() {
    local game
    game="$(find_game)"

    local win64="$game/MISERY/Binaries/Win64"
    local ue4ss="$win64/ue4ss"
    local record="$ue4ss/MiseryModHub-installed.txt"
    local standard_hub="$ue4ss/Mods/MiseryModHub"
    local side_hub="$win64/UE4SSMods/MiseryModHub"
    local external
    external="$(find_override_ue4ss "$win64")"

    local hub
    if [[ -n "$external" && ! -f "$ue4ss/UE4SS.dll" ]]; then
        hub="$side_hub"
    else
        hub="$standard_hub"
    fi

    if [[ "$UNINSTALL" -eq 1 ]]; then
        local folder
        for folder in "$standard_hub" "$side_hub"; do
            if [[ -e "$folder" ]]; then
                rm -rf -- "$folder"
            fi
        done

        local side_root
        side_root="$(dirname "$side_hub")"
        if [[ -d "$side_root" ]] && [[ -z "$(ls -A "$side_root")" ]]; then
            rmdir -- "$side_root"
        fi

        if [[ -f "$record" ]]; then
            local -a files=()
            local relative path
            while IFS= read -r relative || [[ -n "$relative" ]]; do
                relative="${relative//$'\r'/}"
                relative="${relative//\\//}"
                [[ -n "$relative" ]] || continue
                files+=("$relative")
                path="$win64/$relative"
                if [[ -f "$path" ]]; then
                    rm -f -- "$path"
                fi
            done < "$record"
            rm -f -- "$record"

            local -a dirs=()
            for relative in "${files[@]}"; do
                folder="$(dirname "$win64/$relative")"
                while [[ ${#folder} -gt ${#win64} ]]; do
                    dirs+=("$folder")
                    folder="$(dirname "$folder")"
                done
            done

            if [[ ${#dirs[@]} -gt 0 ]]; then
                while IFS= read -r folder; do
                    if [[ -d "$folder" ]] && [[ -z "$(ls -A "$folder")" ]]; then
                        rmdir -- "$folder" 2>/dev/null || true
                    fi
                done < <(printf '%s\n' "${dirs[@]}" | awk '{ print length($0), $0 }' | sort -rn | cut -d' ' -f2- | awk '!seen[$0]++')
            fi
            echo "Removed MISERY Mod Hub and the UE4SS files it installed."
        else
            echo "Removed MISERY Mod Hub. UE4SS was installed by something else and stays."
        fi
        return 0
    fi

    local running=""
    running="$(get_ue4ss_version "$ue4ss")"

    if [[ -f "$ue4ss/UE4SS.dll" && -n "$running" && "$(version_major "$running")" -lt 4 ]]; then
        local source replaced=0 file relative target exists
        source="$(get_ue4ss_source)"
        while IFS= read -r -d '' file; do
            relative="${file#"$source"/}"
            target="$win64/$relative"
            exists=0
            [[ -e "$target" ]] && exists=1
            if [[ "$exists" -eq 1 && "$relative" == ue4ss/Mods/* ]]; then
                continue
            fi
            if [[ "$exists" -eq 1 && ! -e "$target.pre4" ]]; then
                cp -f -- "$target" "$target.pre4"
            fi
            mkdir -p -- "$(dirname "$target")"
            cp -f -- "$file" "$target"
            replaced=$((replaced + 1))
        done < <(find "$source" -type f -print0)
        echo "Upgraded UE4SS $running to 4.0.0 ($replaced files; replaced files kept as *.pre4, your mods in ue4ss/Mods kept)."
    elif [[ -f "$ue4ss/UE4SS.dll" ]]; then
        echo "UE4SS is already installed; keeping it."
    elif [[ -n "$external" ]]; then
        local outside=""
        outside="$(get_ue4ss_version "$external")"
        if [[ -n "$outside" && "$(version_major "$outside")" -lt 4 ]]; then
            echo "Warning: UE4SS $outside in $external is older than 4.0.0, which MISERY Mod Hub needs; update it there."
        fi
        echo "UE4SS from $external is in use (for example MISERY UE4SS); keeping it and adding the Hub next to it."
    else
        local source file relative target
        local -a copied=()
        source="$(get_ue4ss_source)"
        while IFS= read -r -d '' file; do
            relative="${file#"$source"/}"
            target="$win64/$relative"
            mkdir -p -- "$(dirname "$target")"
            cp -f -- "$file" "$target"
            copied+=("$relative")
        done < <(find "$source" -type f -print0)
        mkdir -p -- "$(dirname "$record")"
        printf '%s\n' "${copied[@]}" > "$record"
        echo "Installed UE4SS (${#copied[@]} files)."
    fi

    mkdir -p -- "$hub/Scripts" "$hub/fonts" "$hub/mods"
    cp -f -- "$PAYLOAD_DIR/bootstrap/main.lua" "$hub/Scripts/main.lua"
    : > "$hub/enabled.txt"

    local from_workshop=0
    if [[ "$ITEM_DIR" == */steamapps/workshop/content/* ]]; then
        from_workshop=1
    fi

    if [[ "$from_workshop" -eq 0 ]]; then
        local core="$hub/core"
        rm -rf -- "$core"
        mkdir -p -- "$core"
        local name src
        for name in misery-mod.lua hub CHANGES.txt; do
            src="$ITEM_DIR/$name"
            if [[ -e "$src" ]]; then
                cp -rf -- "$src" "$core/"
            fi
        done
        echo "Hub core copied into $core"
    fi

    echo "MISERY Mod Hub installed into $hub"
    echo "Your own fonts go in $hub/fonts"
    if [[ "$from_workshop" -eq 1 ]]; then
        echo "Start the game; subscribed Hub mods load automatically."
    else
        echo "Unzip Hub mods into $hub/mods, one folder per mod, then start the game."
    fi
    echo "Proton note: ensure Steam Launch Options include WINEDLLOVERRIDES=\"dwmapi=n,b\" so UE4SS loads under Proton."
}

if [[ "$LAUNCH" -eq 0 ]]; then
    invoke_install
    exit 0
fi

# In --launch mode, try to infer GamePath from any command argument if not explicitly provided
if [[ -z "$GAME_PATH" && ${#COMMAND[@]} -gt 0 ]]; then
    arg=""
    for arg in "${COMMAND[@]}"; do
        if [[ -e "$arg" ]]; then
            folder="$(dirname "$arg")"
            while [[ -n "$folder" && "$folder" != "/" ]] && ! test_game "$folder"; do
                folder="$(dirname "$folder")"
            done
            if test_game "$folder"; then
                GAME_PATH="$folder"
                break
            fi
        fi
    done
fi

# Resolve Proton prefix LocalAppData for the install log
LOG_FILE=""
if [[ -n "${STEAM_COMPAT_DATA_PATH:-}" ]]; then
    LOG_FILE="$STEAM_COMPAT_DATA_PATH/pfx/drive_c/users/steamuser/AppData/Local/MISERY/Saved/MiseryMods.hub.install.log"
else
    if resolved_game="$(find_game 2>/dev/null)"; then
        steamapps_dir="$(cd -- "$resolved_game/../.." 2>/dev/null && pwd || true)"
        if [[ -n "$steamapps_dir" && -d "$steamapps_dir/compatdata/$MISERY_APPID/pfx" ]]; then
            LOG_FILE="$steamapps_dir/compatdata/$MISERY_APPID/pfx/drive_c/users/steamuser/AppData/Local/MISERY/Saved/MiseryMods.hub.install.log"
        fi
    fi
fi
if [[ -z "$LOG_FILE" ]]; then
    LOG_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/misery-mod-hub/MiseryMods.hub.install.log"
fi

mkdir -p -- "$(dirname "$LOG_FILE")"
if ! invoke_install > "$LOG_FILE" 2>&1; then
    echo "Install step failed." >> "$LOG_FILE"
fi

if [[ ${#COMMAND[@]} -eq 0 ]]; then
    exit 0
fi

# Ensure Proton loads dwmapi.dll (UE4SS entry point) natively
if [[ -z "${WINEDLLOVERRIDES:-}" ]]; then
    export WINEDLLOVERRIDES="dwmapi=n,b"
elif [[ "$WINEDLLOVERRIDES" != *dwmapi* ]]; then
    export WINEDLLOVERRIDES="${WINEDLLOVERRIDES};dwmapi=n,b"
fi

exec "${COMMAND[@]}"