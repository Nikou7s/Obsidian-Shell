#!/usr/bin/env bash
# Obsidian Shell installer — https://github.com/Nikou7s/Obsidian-Shell
# Usage: bash install.sh [--system | --user | --dir PATH] [--yes] [--uninstall]
set -Eeuo pipefail

REPO="https://github.com/Nikou7s/Obsidian-Shell.git"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
SYSTEM_DIR="/opt/obsidian-shell" USER_DIR="$DATA/obsidian-shell"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/obsh"
ENV_FILE="$CONF/.env" MANIFEST="$CONF/install.env" MARK="# obsidian-shell-launcher"

G= R= Y= C= N=
[[ -t 1 ]] && G=$'\e[32m' R=$'\e[31m' Y=$'\e[33m' C=$'\e[36m' N=$'\e[0m'
log()  { printf '%s[%s]%s %s\n' "$1" "$2" "$N" "$3"; }
info() { log "$C" INFO "$1"; }
ok()   { log "$G" OK "$1"; }
warn() { log "$Y" WARNING "$1"; }
die()  { log "$R" ERROR "$1" >&2; exit 1; }
trap 'die "Failed near line $LINENO."' ERR

# --- Options ------------------------------------------------
START="$(pwd 2>/dev/null || echo "$HOME")"
MODE= CUSTOM= YES=0 UNINSTALL=0
while (( $# )); do
    case "$1" in
        --system|--user) MODE="${1#--}" ;;
        --dir)     [[ $# -ge 2 ]] || die "--dir needs a path."; MODE=custom CUSTOM="$2"; shift ;;
        --dir=*)   MODE=custom CUSTOM="${1#*=}" ;;
        -y|--yes)  YES=1 ;;
        --uninstall) UNINSTALL=1 ;;
        -h|--help) echo "Usage: bash install.sh [--system | --user | --dir PATH] [--yes] [--uninstall]"; exit ;;
        *) die "Unknown option: $1 (see --help)" ;;
    esac
    shift
done
(( EUID )) || die "Run as a normal user; sudo is used only when needed."
cd "$HOME" 2>/dev/null || cd /   # nothing below depends on where the script was started

# --- Helpers ------------------------------------------------
abspath()    { local p="${1/#\~/$HOME}"; [[ $p == /* ]] || p="$START/$p"; realpath -m -- "$p"; }
needs_root() { local p="$1"; while [[ ! -e $p ]]; do p="$(dirname -- "$p")"; done; [[ ! -w $p ]]; }
own()        { if (( ROOT )); then sudo "$@"; else "$@"; fi; }
pip_()       { own env PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_ROOT_USER_ACTION=ignore "$PY" -m pip -q "$@"; }

SUDO_OK=0
get_sudo() {
    (( SUDO_OK )) && return
    command -v sudo >/dev/null || die "sudo is required here. Use --user to install without it."
    sudo -v; SUDO_OK=1
    ( while kill -0 $$ 2>/dev/null; do sudo -n true; sleep 50; done ) 2>/dev/null &
    trap "kill $! 2>/dev/null || true" EXIT
}

set_paths() {
    case "$MODE" in
        system) APP="$SYSTEM_DIR" ;;
        user)   APP="$USER_DIR" ;;
        custom) APP="$(abspath "$CUSTOM")" ;;
    esac
    # A custom folder that already holds other files gets an obsidian-shell subfolder.
    if [[ $MODE == custom && -d $APP && ! -d $APP/.git && -n "$(ls -A -- "$APP" 2>/dev/null)" ]]; then
        APP="$APP/obsidian-shell"
    fi
    if needs_root "$APP"; then ROOT=1 BIN_DIR=/usr/local/bin MAN_ROOT=/usr/local/share/man
    else ROOT=0 BIN_DIR="$HOME/.local/bin" MAN_ROOT="$DATA/man"; fi
    BIN="$BIN_DIR/obsh" MAN="$MAN_ROOT/man1/obsh.1" PY="$APP/.venv/bin/python"
}

# --- Uninstall ----------------------------------------------
if (( UNINSTALL )); then
    if [[ -n $MODE ]]; then set_paths
    elif [[ -f $MANIFEST ]]; then
        source "$MANIFEST"; MODE=custom CUSTOM="$OBSH_APP_DIR"; set_paths
        BIN="$OBSH_BIN" MAN="$OBSH_MAN"
    else die "No install record found. Use --uninstall with --system, --user or --dir PATH."; fi

    case "$APP" in /|/usr|/usr/local|/opt|/home|"$HOME") die "Refusing to remove $APP." ;; esac
    [[ ! -d $APP || ( -f $APP/agent.py && -d $APP/.git ) ]] ||
        die "$APP doesn't look like an Obsidian Shell install. Nothing removed."
    (( ROOT )) && get_sudo
    if [[ -L $BIN && "$(readlink -f -- "$BIN")" == "$APP"/* ]] || grep -qsF "$MARK" "$BIN"; then
        own rm -f -- "$BIN"
    fi
    own rm -f -- "$MAN"
    own rm -rf -- "$APP"
    rm -f -- "$MANIFEST"
    ok "Removed $APP. Your API key is kept in $ENV_FILE."
    exit
fi

# --- 1. Location --------------------------------------------
if [[ -z $MODE ]]; then
    MODE=system
    if (( ! YES )) && [[ -r /dev/tty ]]; then
        printf '\nWhere should Obsidian Shell be installed?\n  1) System-wide  %s (sudo, all users)\n  2) Just for me  %s (no sudo)\n  3) Custom location\nChoice [1]: ' \
            "$SYSTEM_DIR" "$USER_DIR" >/dev/tty
        read -r c </dev/tty || c=
        case "${c:-1}" in
            1) ;;
            2) MODE=user ;;
            3) MODE=custom; printf 'Directory: ' >/dev/tty; read -r CUSTOM </dev/tty || CUSTOM=
               [[ -n $CUSTOM ]] || die "No directory given." ;;
            *) die "Invalid choice: $c" ;;
        esac
    fi
fi
set_paths
(( ROOT )) && get_sudo
info "Installing to $APP"

# --- 2. Prerequisites (git + Python 3.9+ with venv) ---------
PKG="$(for p in apt-get dnf pacman zypper; do command -v "$p" >/dev/null && { echo "$p"; break; }; done || true)"
MISS=()
command -v git >/dev/null || MISS+=(git)
command -v python3 >/dev/null || MISS+=("$([[ $PKG == pacman ]] && echo python || echo python3)")
[[ $PKG == apt-get ]] && ! python3 -c 'import venv, ensurepip' 2>/dev/null && MISS+=(python3-venv)

if (( ${#MISS[@]} )); then
    [[ -n $PKG ]] || die "Please install: ${MISS[*]}"
    get_sudo
    info "Installing ${MISS[*]}..."
    case "$PKG" in
        apt-get) sudo apt-get update -qq; sudo apt-get install -yqq --no-install-recommends "${MISS[@]}" ;;
        dnf)     sudo dnf install -yq "${MISS[@]}" ;;
        pacman)  sudo pacman -S --needed --noconfirm "${MISS[@]}" ;;
        zypper)  sudo zypper -n -q install "${MISS[@]}" ;;
    esac
fi
command -v git >/dev/null && python3 -c 'import sys, venv, ensurepip; sys.exit(sys.version_info < (3, 9))' 2>/dev/null ||
    die "Obsidian Shell needs git and Python 3.9+ with venv support."

# --- 3. Download or update ----------------------------------
own mkdir -p -- "$(dirname -- "$APP")"
if [[ -d $APP/.git ]]; then
    info "Updating existing installation..."; own git -C "$APP" pull -q --ff-only
elif [[ -n "$(ls -A -- "$APP" 2>/dev/null)" ]]; then
    die "$APP is not empty. Choose another location."
else
    info "Downloading..."; own git clone -q --depth 1 "$REPO" "$APP"
fi
for f in agent.py system_scanner.py requirements.txt; do
    [[ -f $APP/$f ]] || die "Missing $f in download."
done

# --- 4. Virtual environment + dependencies (only when changed)
FRESH=0
if ! "$PY" -c '' 2>/dev/null; then
    info "Creating virtual environment..."
    own rm -rf -- "$APP/.venv"; own python3 -m venv "$APP/.venv"; FRESH=1
fi
STAMP="$APP/.venv/.req.sha256"
HASH="$(sha256sum "$APP/requirements.txt" | cut -d' ' -f1)"
if (( FRESH )) || [[ "$(cat "$STAMP" 2>/dev/null)" != "$HASH" ]]; then
    need=600
    grep -qiE '^\s*(streamlit|pandas|pyarrow)' "$APP/requirements.txt" && need=1500
    free="$(df -Pm "$APP" | awk 'NR==2 {print $4}')"
    (( free >= need )) || die "Need about ${need} MB free near $APP (have ${free} MB)."
    (( $(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo) >= 1024 )) || warn "Low RAM: add swap if the install gets killed."
    (( FRESH )) && pip_ install --no-cache-dir -U pip
    info "Installing dependencies..."
    pip_ install --no-cache-dir --prefer-binary -r "$APP/requirements.txt"
    pip_ check >/dev/null || die "Dependency conflict. Run: $PY -m pip check"
    echo "$HASH" | own tee "$STAMP" >/dev/null
else
    ok "Dependencies up to date."
fi
own "$PY" -m compileall -q -l "$APP" >/dev/null   # faster startup where __pycache__ isn't writable

# --- 5. System scan (same telemetry obsh uses) --------------
"$PY" - "$APP" <<'PY' || warn "system_scanner.py failed; obsh will use its own detection."
import sys; sys.path.insert(0, sys.argv[1])
from system_scanner import get_system_telemetry
t = get_system_telemetry() or {}
pm = ", ".join(p for p in t.get("package_managers") or [] if p not in ("bash", "standard")) or "none detected"
print(f"    {t.get('os_name', '?')} ({t.get('architecture', '?')}) | kernel {t.get('kernel', '?')} | packages: {pm}")
PY

# --- 6. API key ---------------------------------------------
mkdir -p "$CONF" && chmod 700 "$CONF"
if [[ -f $ENV_FILE ]]; then
    chmod 600 "$ENV_FILE"
else
    KEY="${GEMINI_API_KEY:-}"
    if [[ -z $KEY && -r /dev/tty ]]; then
        printf 'Gemini API key (hidden, Enter to skip): ' >/dev/tty
        read -rs KEY </dev/tty || KEY=
        echo >/dev/tty
    fi
    if [[ -n $KEY ]]; then
        (umask 077; printf 'GEMINI_API_KEY=%q\n' "$KEY" >"$ENV_FILE"); ok "API key saved."
    else
        warn "No API key yet. Add GEMINI_API_KEY=... to $ENV_FILE"
    fi
    unset KEY
fi

# --- 7. obsh command + manual page --------------------------
own mkdir -p -- "$BIN_DIR"
own tee "$BIN" >/dev/null <<EOF
#!/usr/bin/env bash
$MARK
APP=$(printf %q "$APP")
CFG="\${XDG_CONFIG_HOME:-\$HOME/.config}/obsh/.env"
[[ -f \$CFG ]] && { set -a; . "\$CFG"; set +a; }
if [[ -z "\${GEMINI_API_KEY:-}\${GOOGLE_API_KEY:-}" && " \$* " != *" -h "* && " \$* " != *" --help "* ]]; then
    echo "obsh: no Gemini API key. Add GEMINI_API_KEY=... to \$CFG" >&2; exit 1
fi
exec "\$APP/.venv/bin/python" "\$APP/agent.py" "\$@"
EOF
own chmod 755 "$BIN"

if [[ -f $APP/obsh.1 ]]; then
    d="${MAN%/*}"
    [[ -e $d && ! -d $d ]] && own mv -- "$d" "$d.bak.$(date +%s)"   # stray file where man1/ should be
    own install -Dm644 "$APP/obsh.1" "$MAN"
    command -v mandb >/dev/null && { own mandb -q "$MAN_ROOT" >/dev/null 2>&1 || true; }
fi

# --- 8. Verify + record -------------------------------------
"$PY" -c 'import importlib.util as u; u.find_spec("google.genai") or exit(1)' 2>/dev/null ||
    die "google-genai did not install correctly."
(umask 077; printf 'OBSH_APP_DIR=%q\nOBSH_BIN=%q\nOBSH_MAN=%q\n' "$APP" "$BIN" "$MAN" >"$MANIFEST")

cat <<EOF

${G}Obsidian Shell installed.${N}
  App:      $APP
  Command:  $BIN
  API key:  $ENV_FILE

  Start:  obsh          Dry run:  obsh -n "..."     Manual:  man obsh
  Update: re-run this installer
  Remove: bash $APP/install.sh --uninstall

EOF
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) warn "$BIN_DIR is not on your PATH. Add this to ~/.bashrc or ~/.zshrc:"
       echo "    export PATH=\"$BIN_DIR:\$PATH\"" ;;
esac
