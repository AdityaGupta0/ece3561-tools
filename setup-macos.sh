#!/usr/bin/env bash
# =============================================================================
#  ECE 3561 - VHDL toolchain setup for macOS
#
#  Installs (asking first, the default answer is always shown in capitals):
#    - Homebrew                      (package manager, if missing)
#    - NVC                           (VHDL compiler + simulator)
#    - Visual Studio Code            (+ VHDL-LS, Surfer and Task Buttons extensions)
#    - Surfer                        (standalone waveform viewer app)
#    - vhdl_ls                       (language server, only for non-VS Code editors)
#    - vhdl-run                      (the "simulate" script used by the VS Code tasks)
#  and creates a projects folder with ready-to-use project folders.
#
#  Run it from Terminal, inside the unzipped tooling folder:
#      bash setup-macos.sh
#  Run it again at any time to update everything.
#
#  Options:  --yes             accept every default without asking
#            --projects=DIR    projects folder (default ~/ece-3561-projects)
#
#  Versions are never pinned: Homebrew and the GitHub "latest release" links
#  always give the newest release, so this script should not need updating.
# =============================================================================

set -u

ASSUME_YES=0
PROJECTS_DIR="$HOME/ece-3561-projects"
PROJECT_NAMES="project1 project2 project3"
BIN_DIR="$HOME/.local/bin"
SHARE_DIR="$HOME/.local/share/ece3561"
VSCODE_EXTENSIONS="hbohlin.vhdl-ls surfer-project.surfer spencerwmiles.vscode-task-buttons"
VHDL_LS_URL="https://github.com/VHDL-LS/rust_hdl/releases/latest/download/vhdl_ls-aarch64-apple-darwin.zip"

for a in "$@"; do
    case "$a" in
        -y|--yes)     ASSUME_YES=1 ;;
        --projects=*) PROJECTS_DIR="${a#*=}" ;;
        -h|--help)    sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $a"; exit 1 ;;
    esac
done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
[ -f "$HERE/bin/vhdl-run" ] && [ -d "$HERE/template/project" ] || {
    echo "Run this script from inside the ECE 3561 tooling folder (bin/ and template/ must be next to it)."; exit 1; }

# ---- helpers ------------------------------------------------------------------
B=$'\033[1m'; R=$'\033[31m'; G=$'\033[32m'; Y=$'\033[33m'; C=$'\033[36m'; N=$'\033[0m'
section() { printf '\n%s== %s ==%s\n' "$B$C" "$*" "$N"; }
ok()      { printf '%s[ OK ]%s %s\n' "$G" "$N" "$*"; }
note()    { printf '       %s\n' "$*"; }
warn()    { printf '%s[WARN]%s %s\n' "$Y" "$N" "$*"; }
err()     { printf '%s[FAIL]%s %s\n' "$R" "$N" "$*"; }
SUMMARY=()
add_summary() { SUMMARY+=("$*"); }

# ask "Question" Y|N  -> returns 0 for yes.  Reads the terminal directly so the
# script also works when piped into bash.
ask() {
    local q="$1" def="$2" hint reply
    if [ "$def" = Y ]; then hint="[Y/n]"; else hint="[y/N]"; fi
    if [ "$ASSUME_YES" = 1 ]; then
        printf '%s?%s %s %s %s\n' "$B" "$N" "$q" "$hint" "$def"
        [ "$def" = Y ]; return
    fi
    while :; do
        printf '%s?%s %s %s ' "$B" "$N" "$q" "$hint"
        read -r reply < /dev/tty || reply=""
        case "${reply:-$def}" in
            [Yy]|[Yy][Ee][Ss]) return 0 ;;
            [Nn]|[Nn][Oo])     return 1 ;;
        esac
    done
}

ask_value() {  # ask_value "Question" default -> echoes the answer
    local reply
    if [ "$ASSUME_YES" = 1 ]; then echo "$2"; return; fi
    printf '%s?%s %s [%s] ' "$B" "$N" "$1" "$2" > /dev/tty
    read -r reply < /dev/tty || reply=""
    echo "${reply:-$2}"
}

have() { command -v "$1" >/dev/null 2>&1; }

cat <<EOF
${B}ECE 3561 - VHDL tools setup (macOS)${N}
This installs NVC, VS Code, Surfer and the class scripts, and sets up your
project folders. Each step asks first; just press Enter to accept the
default (the capital letter). Your password may be asked for by Homebrew.
EOF

[ "$(uname)" = Darwin ] || { err "This script is for macOS."; exit 1; }

# ---- 1. Homebrew ---------------------------------------------------------------
section "Homebrew (package manager)"
for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if ! have brew && [ -x "$p" ]; then eval "$("$p" shellenv)"; fi
done
if have brew; then
    ok "Homebrew found: $(command -v brew)"
else
    note "Homebrew is needed to install NVC and keep everything up to date (https://brew.sh)."
    if ask "Install Homebrew?" Y; then
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" < /dev/tty
        for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do
            [ -x "$p" ] && eval "$("$p" shellenv)" && break
        done
        if have brew; then
            ok "Homebrew installed"
            if ! grep -qs 'brew shellenv' "$HOME/.zprofile"; then
                printf '\n# Homebrew\neval "$(%s shellenv)"\n' "$(command -v brew)" >> "$HOME/.zprofile"
            fi
        else
            err "Homebrew did not install. Fix the problem above and run this script again."; exit 1
        fi
    else
        err "Homebrew is required for NVC on macOS. Stopping."; exit 1
    fi
fi

brew_has() { brew list --formula --versions "$1" >/dev/null 2>&1 || brew list --cask --versions "$1" >/dev/null 2>&1; }

# ---- 2. NVC -----------------------------------------------------------------------
section "NVC (VHDL simulator)"
if brew_has nvc; then
    ok "NVC installed: $(nvc --version | head -n 1)"
    if ask "Update NVC to the latest version (if there is a newer one)?" Y; then
        brew upgrade nvc 2>&1 | tail -n 2; ok "$(nvc --version | head -n 1)"
    fi
    add_summary "NVC: $(nvc --version | head -n 1)"
elif have nvc; then
    ok "NVC found (not installed by Homebrew): $(nvc --version | head -n 1)"
    note "Leaving it alone. The class scripts are tested with NVC 1.23; older versions may not work."
    add_summary "NVC: $(nvc --version | head -n 1) (existing install)"
elif ask "Install NVC?" Y; then
    if brew install nvc; then ok "$(nvc --version | head -n 1)"; add_summary "NVC: installed"
    else err "NVC did not install"; add_summary "NVC: FAILED"; fi
else
    warn "Skipped NVC. You cannot simulate without it."; add_summary "NVC: skipped"
fi

# ---- 3. VS Code ----------------------------------------------------------------------
section "Visual Studio Code (editor)"
find_code() {
    if have code; then command -v code; return; fi
    for app in "/Applications/Visual Studio Code.app" "$HOME/Applications/Visual Studio Code.app"; do
        [ -x "$app/Contents/Resources/app/bin/code" ] && { echo "$app/Contents/Resources/app/bin/code"; return; }
    done
}
CODE="$(find_code)"
USE_VSCODE=0
if [ -n "$CODE" ]; then
    ok "VS Code found"
    USE_VSCODE=1
else
    note "VS Code is the recommended editor for this class (you may use another one)."
    if ask "Install VS Code?" Y; then
        if brew install --cask visual-studio-code; then
            CODE="$(find_code)"; ok "VS Code installed"; USE_VSCODE=1
        else
            err "VS Code did not install"
        fi
    else
        note "OK, no VS Code. You can run simulations from a terminal with: vhdl-run <testbench.vhd>"
    fi
fi

if [ "$USE_VSCODE" = 1 ] && [ -n "$CODE" ]; then
    note "Extensions: VHDL-LS (error checking), Surfer (waveforms in VS Code),"
    note "            Task Buttons (the Simulate button)."
    if ask "Install/update the VS Code extensions for this class?" Y; then
        for e in $VSCODE_EXTENSIONS; do
            if "$CODE" --install-extension "$e" --force >/dev/null 2>&1; then ok "Extension $e"
            else err "Could not install extension $e (try from the Extensions panel)"; fi
        done
        add_summary "VS Code: with class extensions"
    else
        add_summary "VS Code: extensions skipped"
    fi
    # Put "code" on the PATH (handy: "code ." opens a folder from Terminal).
    if ! have code && [ -n "$CODE" ]; then
        mkdir -p "$BIN_DIR" && ln -sf "$CODE" "$BIN_DIR/code"
    fi
elif [ -z "$CODE" ]; then
    add_summary "VS Code: not installed"
fi

# ---- 4. Surfer app ------------------------------------------------------------------------
section "Surfer (standalone waveform viewer)"
if [ "$USE_VSCODE" = 1 ]; then
    note "The Surfer VS Code extension already shows waveforms inside VS Code."
    note "The standalone app is optional (bigger window, works without VS Code)."
fi
if brew_has surfer; then
    ok "Surfer installed"
    if ask "Update Surfer to the latest version?" Y; then brew upgrade surfer 2>&1 | tail -n 2; fi
    add_summary "Surfer app: installed"
elif ask "Install the Surfer app?" Y; then
    if brew install surfer; then ok "Surfer installed"; add_summary "Surfer app: installed"
    else err "Surfer did not install"; add_summary "Surfer app: FAILED"; fi
else
    add_summary "Surfer app: skipped"
fi

# ---- 5. vhdl_ls (other editors only) ---------------------------------------------------------
section "VHDL-LS language server (for editors other than VS Code)"
if [ "$USE_VSCODE" = 1 ]; then
    note "Not needed: the VS Code VHDL-LS extension includes it. Skipping."
elif [ "$(uname -m)" != arm64 ]; then
    warn "Pre-built vhdl_ls is only provided for Apple Silicon Macs. See the setup guide."
elif ask "Install the vhdl_ls language server for your editor?" Y; then
    tmp="$(mktemp -d)"
    if curl -fsSL -o "$tmp/vhdl_ls.zip" "$VHDL_LS_URL" && unzip -q "$tmp/vhdl_ls.zip" -d "$tmp/x"; then
        src="$(dirname "$(dirname "$(find "$tmp/x" -type f -name vhdl_ls | head -n 1)")")"
        rm -rf "$SHARE_DIR/vhdl_ls" && mkdir -p "$SHARE_DIR" "$BIN_DIR"
        mv "$src" "$SHARE_DIR/vhdl_ls"   # keep bin/ and vhdl_libraries/ together
        ln -sf "$SHARE_DIR/vhdl_ls/bin/vhdl_ls" "$BIN_DIR/vhdl_ls"
        ok "vhdl_ls installed: $BIN_DIR/vhdl_ls"
        add_summary "vhdl_ls: $BIN_DIR/vhdl_ls"
    else
        err "Download failed: $VHDL_LS_URL"; add_summary "vhdl_ls: FAILED"
    fi
    rm -rf "$tmp"
fi

# ---- 6. vhdl-run ---------------------------------------------------------------------------
section "vhdl-run (compile + simulate script)"
note "This is the command the VS Code Simulate button runs."
if ask "Install vhdl-run to $BIN_DIR?" Y; then
    mkdir -p "$BIN_DIR"
    cp "$HERE/bin/vhdl-run" "$BIN_DIR/vhdl-run" && chmod +x "$BIN_DIR/vhdl-run"
    ok "Installed $BIN_DIR/vhdl-run"
    add_summary "vhdl-run: $BIN_DIR/vhdl-run"
else
    add_summary "vhdl-run: skipped (the Simulate button will not work)"
fi

# Make sure ~/.local/bin is on the PATH for new terminals and for VS Code.
if [ -d "$BIN_DIR" ]; then
    line='export PATH="$HOME/.local/bin:$PATH"'
    for rc in "$HOME/.zprofile" "$HOME/.bash_profile"; do
        if [ "$rc" = "$HOME/.bash_profile" ] && [ ! -f "$rc" ]; then continue; fi
        grep -qsF '.local/bin' "$rc" || { printf '\n# ECE 3561 tools\n%s\n' "$line" >> "$rc"; note "Added ~/.local/bin to PATH in $rc"; }
    done
    export PATH="$BIN_DIR:$PATH"
fi

# ---- 7. Project folders ---------------------------------------------------------------------
section "Project folders"
copy_template() {  # copy_template <dest> : add the class files without overwriting anything
    local dest="$1"
    mkdir -p "$dest/.vscode"
    for f in vhdl_ls.toml .vscode/tasks.json .vscode/settings.json .vscode/extensions.json; do
        if [ -e "$dest/$f" ]; then note "kept existing $dest/$f"
        else cp "$HERE/template/project/$f" "$dest/$f"; fi
    done
}
if ask "Create the class project folders?" Y; then
    PROJECTS_DIR="$(ask_value "Where should they go?" "$PROJECTS_DIR")"
    PROJECTS_DIR="${PROJECTS_DIR/#\~/$HOME}"
    mkdir -p "$PROJECTS_DIR" || { err "Cannot create $PROJECTS_DIR"; exit 1; }
    for p in example $PROJECT_NAMES; do copy_template "$PROJECTS_DIR/$p"; done
    for f in "$HERE"/template/example/*.vhd; do
        [ -e "$PROJECTS_DIR/example/$(basename "$f")" ] || cp "$f" "$PROJECTS_DIR/example/"
    done
    ok "Projects folder: $PROJECTS_DIR  (example, $(echo $PROJECT_NAMES | sed 's/ /, /g'))"
    add_summary "Projects: $PROJECTS_DIR"
else
    PROJECTS_DIR=""
    note "To set up a project yourself, copy the files in template/project into it."
fi

# ---- 8. Self-test -------------------------------------------------------------------------------
section "Self-test"
if have nvc && have vhdl-run; then
    t="$(mktemp -d)"
    cp "$HERE/template/project/vhdl_ls.toml" "$HERE"/template/example/*.vhd "$t/"
    if vhdl-run "$t/counter_tb.vhd" > "$t/log.txt" 2>&1; then
        ok "Compiled and simulated the example counter. Everything works."
        add_summary "Self-test: PASSED"
    else
        err "The example simulation failed:"; sed 's/^/       /' "$t/log.txt"
        add_summary "Self-test: FAILED (see above)"
    fi
    rm -rf "$t"
else
    warn "Skipped: NVC or vhdl-run is not installed."
fi

# ---- summary -------------------------------------------------------------------------------------
section "Summary"
for s in ${SUMMARY[@]+"${SUMMARY[@]}"}; do note "$s"; done
cat <<EOF

${B}Next steps${N}
  1. Quit and reopen Terminal and VS Code, so they see the new PATH.
  2. In VS Code: File > Open Folder... and pick ONE project folder
     (e.g. ${PROJECTS_DIR:-your project folder}/example), not the folder above it.
  3. Open the testbench (counter_tb.vhd) and click "Simulate" in the status bar,
     or press Cmd+Shift+B. Then click waves/counter_tb.fst to view the waveform.
  Run this script again any time to update the tools.
EOF

if [ "$USE_VSCODE" = 1 ] && [ -n "$CODE" ] && [ -n "$PROJECTS_DIR" ]; then
    if ask "Open the example project in VS Code now?" Y; then
        "$CODE" "$PROJECTS_DIR/example" "$PROJECTS_DIR/example/counter_tb.vhd" >/dev/null 2>&1 &
    fi
fi
