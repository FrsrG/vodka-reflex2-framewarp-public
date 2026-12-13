#!/usr/bin/env bash
# Reflex 2 Frame Warp + smearing fix for VODKA v0.7.0 on Linux (Proton or Wine, started with linux/run.sh).
#
#   cd /path/to/vodka      # the folder with vodka.exe and linux/run.sh
#   curl -fsSL https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install-linux.sh | bash
#   ... | bash -s -- /path/to/vodka        another folder
#   ... | bash -s -- --uninstall           undo
#
# EXPERIMENTAL: written from VODKA's Linux scripts and not run on a Linux PC. Whether NVIDIA's Frame Warp
# itself works under Proton is not known. The undo puts everything back.
#
# What it changes, all inside your VODKA folder and its data folder:
#   1. vodka.exe                -> the patched build (your original is kept as vodka-stock.exe)
#   2. dlss/nvngx_latewarp.dll  (only if it is not there already)
#   3. settings.ini             -> frame_warp = on under [picture] (a copy is kept as settings.ini.before-fw)
#   4. linux/run-fw.sh          a wrapper around linux/run.sh that sets the three Frame Warp variables
set -euo pipefail

VODKA_COMMIT=ad61e45      # VODKA v0.7.0
VODKA_NAME=v0.7.0
FW_URL=https://github.com/tomk134/vodka-fw/releases/download/v0.7.0-fw4/vodka-fw.exe
FW_SHA=0fb0207ad223ca45f8b8226c608754783ac2be16c023f09de5563d5fb2baf4c6
DLL_URL=https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/download/v0.7.0-fw4/nvngx_latewarp.dll
DLL_SHA=4cd075c1602458f731480db39c8c84965fb15c36e77c5ecc3304a6c199a893d2
TITLE_ID=7952987A

say()  { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
good() { printf '   %s\n' "$*"; }
warn() { printf '   ! %s\n' "$*" >&2; }
die()  { printf '\nStopped: %s\n' "$*" >&2; exit 1; }

sha_of()   { sha256sum -- "$1" | cut -d' ' -f1; }
build_id() { grep -aoE 'VODKA-BUILD-ID:[^;]{1,80};' -- "$1" | head -n 1 | sed -e 's/^VODKA-BUILD-ID://' -e 's/;$//' || true; }

# Sets frame_warp = on under [picture], keeping every other line and the file's line endings.
frame_warp_on() {
    awk '
        function emit(text) { print text cr }
        function blanks() { while (pending > 0) { emit(""); pending-- } }
        BEGIN { insec = 0; done = 0; seen = 0; pending = 0; cr = "" }
        {
            line = $0
            if (NR == 1 && line ~ /\r$/) cr = "\r"
            sub(/\r$/, "", line)
            if (line ~ /^[ \t]*$/) { pending++; next }
            if (line ~ /^[ \t]*\[/) {
                if (insec && !done) { emit("frame_warp = on"); done = 1 }
                insec = (tolower(line) ~ /^[ \t]*\[picture\][ \t]*$/)
                if (insec) seen = 1
            } else if (insec && tolower(line) ~ /^[ \t]*frame_warp[ \t]*=/) {
                if (!done) { blanks(); emit("frame_warp = on"); done = 1 }
                next
            }
            blanks()
            emit(line)
        }
        END {
            if (insec && !done) { emit("frame_warp = on"); done = 1 }
            if (!seen) { if (NR > 0) emit(""); emit("[picture]"); emit("frame_warp = on"); pending = 0 }
            blanks()
        }
    ' "$1"
}

dir=
uninstall=0
for arg in "$@"; do
    case $arg in
        --uninstall) uninstall=1 ;;
        -h|--help) sed -n '2,16p' -- "${BASH_SOURCE[0]:-/dev/null}" 2>/dev/null | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) die "Unknown option $arg. Use: [VODKA folder] [--uninstall]" ;;
        *) dir=$arg ;;
    esac
done

for tool in curl sha256sum awk grep sed; do
    command -v "$tool" >/dev/null 2>&1 || die "This needs '$tool'. Install it with your package manager and run this again."
done

say ''
say "Reflex 2 Frame Warp + smearing fix for VODKA $VODKA_NAME (Linux, experimental)"

step 'Finding your VODKA folder'
dir=${dir:-$PWD}
[[ -f $dir/vodka.exe ]] || die "No vodka.exe in '$dir'. Run this from the folder with vodka.exe and linux/run.sh, or give that folder as the first argument."
dir=$(cd -- "$dir" && pwd)
exe=$dir/vodka.exe
stock=$dir/vodka-stock.exe
wrapper=$dir/linux/run-fw.sh
good "$dir"
[[ -f $dir/linux/run.sh ]] || warn "linux/run.sh is not in this folder. Use a portable ZIP that includes the linux directory."
if command -v pgrep >/dev/null 2>&1 && pgrep -f '[v]odka\.exe' >/dev/null 2>&1; then
    die 'Close the game first (vodka.exe is running), then run this again.'
fi

if ((uninstall)); then
    step 'Putting the original vodka.exe back'
    if [[ -f $stock ]]; then
        mv -f -- "$stock" "$exe"
        good "vodka.exe is the original again (build $(build_id "$exe"))."
    else
        warn 'No vodka-stock.exe here, so vodka.exe was left as it is. Extract vodka.exe from the portable ZIP to get the original.'
    fi
    step 'Removing linux/run-fw.sh'
    if [[ -f $wrapper ]]; then rm -f -- "$wrapper"; good 'Removed.'; else good 'It was not there.'; fi
    say ''
    say 'Done. nvngx_latewarp.dll and the frame_warp line in settings.ini were left in place; they do nothing harmful.'
    say 'Start the game with linux/run.sh again.'
    exit 0
fi

step 'Checking your VODKA version'
build=$(build_id "$exe")
[[ -n $build ]] || die "vodka.exe in $dir has no build id, so it is not a VODKA build this fix knows. Nothing was changed."
[[ $build == "$VODKA_COMMIT"* ]] || die "This fix is made for VODKA $VODKA_NAME, and yours is another version (build $build). Use the $VODKA_NAME portable ZIP and run this again. If yours is newer than $VODKA_NAME, the fix has not been moved to it yet. Nothing was changed."
current=0
if [[ $build == *-fw-* ]]; then
    if [[ $(sha_of "$exe") == "$FW_SHA" ]]; then
        current=1
        good "vodka.exe is already the patched build ($build)."
    else
        good "vodka.exe is an older patched build ($build); it will be replaced by the newest."
    fi
else
    good "Original VODKA $VODKA_NAME (build $build)."
fi

temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT

step 'Patched vodka.exe'
if ((current)); then
    good 'Nothing to download.'
else
    say '   Downloading (about 27 MB)...'
    curl -fsSL -o "$temp/vodka-fw.exe" "$FW_URL" || die 'Could not download the patched vodka.exe. Nothing was changed.'
    got=$(sha_of "$temp/vodka-fw.exe")
    [[ $got == "$FW_SHA" ]] || die "The downloaded vodka-fw.exe is not the expected file (SHA-256 $got, expected $FW_SHA). Nothing was changed."
    if [[ $build != *-fw-* ]]; then
        cp -f -- "$exe" "$stock"
        good 'Your original was saved as vodka-stock.exe.'
    elif [[ ! -f $stock ]]; then
        warn 'No vodka-stock.exe to keep: the original was already replaced before this run.'
    fi
    cp -f -- "$temp/vodka-fw.exe" "$exe"
    good "vodka.exe is now the patched build ($(build_id "$exe"))."
fi

step 'nvngx_latewarp.dll (NVIDIA Reflex 2)'
dlss=$dir/dlss
if [[ ${LARP_DLSS_PATH:-} == /* && -d $LARP_DLSS_PATH ]]; then dlss=$LARP_DLSS_PATH; fi
mkdir -p -- "$dlss"
[[ -f $dlss/nvngx_dlss.dll ]] || warn "nvngx_dlss.dll is not in $dlss. Frame Warp needs DLSS: put the DLSS files there (or set LARP_DLSS_PATH) first."
dll=$dlss/nvngx_latewarp.dll
if [[ -f $dll && $(sha_of "$dll") == "$DLL_SHA" ]]; then
    good "Already there (version 310.7.0.0): $dll"
elif [[ -f $dll ]]; then
    good "Another version is already there and was kept: $dll"
else
    say '   Downloading (under 1 MB)...'
    curl -fsSL -o "$temp/nvngx_latewarp.dll" "$DLL_URL" || die "Could not download nvngx_latewarp.dll. vodka.exe is already the patched build; run this again or put the DLL in $dlss yourself."
    got=$(sha_of "$temp/nvngx_latewarp.dll")
    [[ $got == "$DLL_SHA" ]] || die "The downloaded nvngx_latewarp.dll is not the expected file (SHA-256 $got, expected $DLL_SHA). It was not installed."
    cp -f -- "$temp/nvngx_latewarp.dll" "$dll"
    good "Installed (version 310.7.0.0): $dll"
fi

step 'settings.ini: frame_warp = on'
# Same order as linux/common.sh.
data=${LARP_LINUX_DATA:-${LARP_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/vodka/data}}
settings=$data/$TITLE_ID/settings.ini
if [[ -f $settings ]]; then
    frame_warp_on "$settings" >"$temp/settings.ini"
    if cmp -s -- "$settings" "$temp/settings.ini"; then
        good "Already on in $settings"
    else
        [[ -f $settings.before-fw ]] || cp -- "$settings" "$settings.before-fw"
        cat -- "$temp/settings.ini" >"$settings"
        good "Turned on in $settings"
    fi
else
    warn "No settings.ini at $settings. Start the game once, close it, and run this again,"
    warn 'or add this line under [picture] in your settings.ini yourself:   frame_warp = on'
fi

step 'linux/run-fw.sh'
mkdir -p -- "$dir/linux"
cat >"$wrapper" <<'WRAPPER'
#!/usr/bin/env bash
# Made by install-linux.sh (Frame Warp + smearing fix). Same options as linux/run.sh.
# Set any of these yourself before calling it to override the value.
export LARP_FRAME_WARP_WITH_FG=${LARP_FRAME_WARP_WITH_FG-1}
export LARP_FRAME_WARP_ORBIT=${LARP_FRAME_WARP_ORBIT-0}
export LARP_FRAME_WARP_PITCH=${LARP_FRAME_WARP_PITCH-0}
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/run.sh" "$@"
WRAPPER
chmod +x -- "$wrapper"
good "$wrapper"

say ''
say 'Done.'
say 'Start the game with linux/run-fw.sh instead of linux/run.sh, with the same options, for example:'
say '   bash linux/run-fw.sh "/path/to/title" -- --console series-s'
say 'Look in the terminal output for "frame warp (Reflex 2): NGX feature 15 created". If it is not there,'
say 'Frame Warp does not run on your setup; the game still plays as before.'
say ''
say "This fix is for VODKA $VODKA_NAME: after you move to another VODKA version, run this again."
say 'To undo everything, run this again with --uninstall.'
