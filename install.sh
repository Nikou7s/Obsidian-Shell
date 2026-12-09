#!/usr/bin/env bash
# ============================================================
# OBSIDIAN SHELL - SYSTEM-WIDE LINUX INSTALLER
# https://github.com/Nikou7s/Obsidian-Shell
#
#   ./install.sh               install, or update an existing install
#   ./install.sh --uninstall   remove (keeps your API key config)
# ============================================================

set -Eeuo pipefail

REPO_URL="https://github.com/Nikou7s/Obsidian-Shell.git"
APP_DIR="/opt/obsidian-shell"
VENV_PY="$APP_DIR/.venv/bin/python"
REQ_STAMP="$APP_DIR/.venv/.requirements.sha256"
BIN_FILE="/usr/local/bin/obsh"
MAN_ROOT="/usr/local/share/man"
MAN_DIR="$MAN_ROOT/man1"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/obsh"
ENV_FILE="$CONFIG_DIR/.env"

if [[ -t 1 ]]; then
    GREEN=$'\033[0;32m' RED=$'\033[0;31m' YELLOW=$'\033[1;33m' CYAN=$'\033[0;36m' RESET=$'\033[0m'
else
    GREEN="" RED="" YELLOW="" CYAN="" RESET=""
fi

info()    { printf '%s[INFO]%s %s\n'    "$CYAN"   "$RESET" "$1"; }
success() { printf '%s[OK]%s %s\n'      "$GREEN"  "$RESET" "$1"; }
warn()    { printf '%s[WARNING]%s %s\n' "$YELLOW" "$RESET" "$1"; }
error()   { printf '%s[ERROR]%s %s\n'   "$RED"    "$RESET" "$1" >&2; exit 1; }

trap 'error "Installation failed near line $LINENO."' ERR

# Quiet, lean pip running inside the app's virtual environment.
vpip() {
    sudo env PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_ROOT_USER_ACTION=ignore \
        "$VENV_PY" -m pip "$@"
}

# ------------------------------------------------------------
# 1. Privileges (+ keep sudo alive during long installs)
# ------------------------------------------------------------

[[ "$EUID" -ne 0 ]] || error "Run this installer as a normal user, not root."
command -v sudo >/dev/null 2>&1 || error "sudo is required."

case "${1:-}" in
    "" ) ;;
    --uninstall )
        sudo -v
        sudo rm -rf -- "$APP_DIR"
        sudo rm -f -- "$BIN_FILE" "$MAN_DIR/obsh.1"
        success "Obsidian Shell removed."
        info "Your API key config was kept in $CONFIG_DIR (delete it manually if you want)."
        exit 0
        ;;
    * ) error "Unknown option: $1 (use --uninstall or no arguments)" ;;
esac

sudo -v
( while kill -0 "$$" 2>/dev/null; do sudo -n true; sleep 50; done ) 2>/dev/null &
KEEPALIVE_PID=$!
trap 'kill "$KEEPALIVE_PID" 2>/dev/null || true' EXIT

# ------------------------------------------------------------
# 2. Bootstrap prerequisites (git + Python 3.9+ with venv)
#    The full system scan runs later via system_scanner.py,
#    which itself needs git (to clone) and Python (to run).
# ------------------------------------------------------------

PKG=""
for candidate in apt-get dnf pacman zypper; do
    if command -v "$candidate" >/dev/null 2>&1; then PKG="$candidate"; break; fi
done

MISSING=()
command -v git >/dev/null 2>&1 || MISSING+=(git)
if ! command -v python3 >/dev/null 2>&1; then
    [[ "$PKG" == pacman ]] && MISSING+=(python) || MISSING+=(python3)
fi
if [[ "$PKG" == apt-get ]] && ! python3 -c 'import venv, ensurepip' >/dev/null 2>&1; then
    MISSING+=(python3-venv)
fi

if (( ${#MISSING[@]} > 0 )); then
    [[ -n "$PKG" ]] || error "Missing ${MISSING[*]} and no supported package manager found. Install them manually."
    info "Installing prerequisites: ${MISSING[*]}"
    case "$PKG" in
        apt-get) sudo apt-get update -qq
                 sudo apt-get install -y -qq --no-install-recommends "${MISSING[@]}" ;;
        dnf)     sudo dnf install -y -q "${MISSING[@]}" ;;
        pacman)  sudo pacman -S --needed --noconfirm "${MISSING[@]}" ;;
        zypper)  sudo zypper -q --non-interactive install "${MISSING[@]}" ;;
    esac
fi

command -v git >/dev/null 2>&1     || error "git is missing."
command -v python3 >/dev/null 2>&1 || error "Python 3 is missing."
python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' || error "Python 3.9 or newer is required."
python3 -c 'import venv, ensurepip' >/dev/null 2>&1 || error "Python venv support is unavailable."
success "Prerequisites ready."

# ------------------------------------------------------------
# 3. Clone or update the repository
# ------------------------------------------------------------

if [[ -d "$APP_DIR/.git" ]]; then
    info "Existing installation found. Updating..."
    sudo git -C "$APP_DIR" pull --ff-only -q
elif [[ -e "$APP_DIR" ]]; then
    error "$APP_DIR exists but is not a Git repository. Refusing to overwrite."
else
    info "Downloading Obsidian Shell..."
    sudo git clone -q --depth 1 "$REPO_URL" "$APP_DIR"
fi

for FILE in agent.py system_scanner.py requirements.txt; do
    [[ -f "$APP_DIR/$FILE" ]] || error "Missing project file: $FILE"
done
success "Source ready."

# ------------------------------------------------------------
# 4. Virtual environment + dependencies (skipped if unchanged)
# ------------------------------------------------------------

FRESH_VENV=0
if [[ ! -x "$VENV_PY" ]] || ! "$VENV_PY" -c '' >/dev/null 2>&1; then
    info "Creating virtual environment..."
    sudo rm -rf -- "$APP_DIR/.venv"
    sudo python3 -m venv "$APP_DIR/.venv"
    FRESH_VENV=1
fi

REQ_HASH="$(sha256sum "$APP_DIR/requirements.txt" | cut -d' ' -f1)"

if [[ "$FRESH_VENV" -eq 1 || "$(cat "$REQ_STAMP" 2>/dev/null)" != "$REQ_HASH" ]]; then
    # Size the resource check to what's actually being installed.
    NEED_MB=600
    if grep -qiE '^\s*(streamlit|pandas|pyarrow)' "$APP_DIR/requirements.txt"; then
        NEED_MB=1500
    fi
    FREE_MB="$(df -Pm "$APP_DIR" | awk 'NR==2 {print $4}')"
    RAM_MB="$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)"
    (( FREE_MB >= NEED_MB )) || error "Need about ${NEED_MB} MB free near $APP_DIR, only ${FREE_MB} MB available."
    if (( RAM_MB < 1024 )); then
        warn "Low RAM (${RAM_MB} MB). If the install is killed, add swap and re-run."
    fi

    if [[ "$FRESH_VENV" -eq 1 ]]; then
        vpip install -q --no-cache-dir --upgrade pip
    fi

    info "Installing dependencies (this can take a minute)..."
    vpip install -q --no-cache-dir --prefer-binary -r "$APP_DIR/requirements.txt"
    vpip check >/dev/null || error "Dependency conflict detected. Run: $VENV_PY -m pip check"
    printf '%s\n' "$REQ_HASH" | sudo tee "$REQ_STAMP" >/dev/null
    success "Dependencies installed."
else
    success "Dependencies unchanged. Skipping install."
fi

# Precompile app code: users can't write __pycache__ in /opt,
# so without this Python recompiles agent.py on every launch.
sudo "$VENV_PY" -m compileall -q -l "$APP_DIR" >/dev/null

# ------------------------------------------------------------
# 5. System scan (same telemetry obsh uses at runtime)
# ------------------------------------------------------------

info "Scanning this system with system_scanner.py..."
"$VENV_PY" - "$APP_DIR" <<'PY' || warn "System scanner failed. obsh will fall back to its own detection."
import sys
sys.path.insert(0, sys.argv[1])
from system_scanner import get_system_telemetry

t = get_system_telemetry() or {}
pms = [p for p in (t.get("package_managers") or [])
       if isinstance(p, str) and p not in ("bash", "standard")]
rows = [
    ("OS", f"{t.get('os_name', 'unknown')} ({t.get('architecture', '?')})"),
    ("Kernel", t.get("kernel", "?")),
    ("Package tools", ", ".join(pms) or "none detected"),
]
for key, value in rows:
    print(f"    {key:<14}: {value}")
PY

# ------------------------------------------------------------
# 6. Per-user Gemini API key
# ------------------------------------------------------------

mkdir -p "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"

if [[ -f "$ENV_FILE" ]]; then
    chmod 600 "$ENV_FILE"
    success "Existing API key config kept."
else
    API_KEY="${GEMINI_API_KEY:-}"
    if [[ -z "$API_KEY" && -r /dev/tty ]]; then
        printf 'Enter your Gemini API key (input hidden, Enter to skip): ' >/dev/tty
        IFS= read -rs API_KEY </dev/tty || true
        printf '\n' >/dev/tty
    fi
    if [[ -n "$API_KEY" ]]; then
        ( umask 077; printf 'GEMINI_API_KEY=%q\n' "$API_KEY" > "$ENV_FILE" )
        success "API key saved."
    else
        warn "No API key set. Add GEMINI_API_KEY=... to $ENV_FILE later."
    fi
    unset API_KEY
fi

# ------------------------------------------------------------
# 7. Global obsh command
# ------------------------------------------------------------

sudo tee "$BIN_FILE" >/dev/null <<'LAUNCHER'
#!/usr/bin/env bash
APP_DIR="/opt/obsidian-shell"
ENV_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/obsh/.env"

[[ -x "$APP_DIR/.venv/bin/python" ]] || {
    echo "obsh: installation is incomplete. Re-run the installer." >&2
    exit 1
}

if [[ -f "$ENV_FILE" ]]; then
    set -a; source "$ENV_FILE"; set +a
fi

if [[ -z "${GEMINI_API_KEY:-}${GOOGLE_API_KEY:-}" && " $* " != *" -h "* && " $* " != *" --help "* ]]; then
    echo "obsh: no Gemini API key. Add GEMINI_API_KEY=... to $ENV_FILE" >&2
    exit 1
fi

exec "$APP_DIR/.venv/bin/python" "$APP_DIR/agent.py" "$@"
LAUNCHER
sudo chmod 755 "$BIN_FILE"
success "Command registered: obsh"

# ------------------------------------------------------------
# 8. Manual page (re-indexes only /usr/local, not the whole system)
# ------------------------------------------------------------

if [[ -f "$APP_DIR/obsh.1" ]]; then
    if [[ -e "$MAN_DIR" && ! -d "$MAN_DIR" ]]; then
        warn "$MAN_DIR is a file, not a folder. Moving it aside."
        sudo mv -- "$MAN_DIR" "$MAN_DIR.bak.$(date +%s)"
    fi
    sudo install -Dm644 "$APP_DIR/obsh.1" "$MAN_DIR/obsh.1"
    if command -v mandb >/dev/null 2>&1; then
        sudo mandb -q "$MAN_ROOT" >/dev/null 2>&1 || true
    fi
    success "Manual page installed."
fi

# ------------------------------------------------------------
# 9. Lightweight verification (checks, doesn't import heavy libs)
# ------------------------------------------------------------

"$VENV_PY" - <<'PY' || error "Core dependency google-genai is missing."
import importlib.util, sys
try:
    ok = importlib.util.find_spec("google.genai") is not None
except ModuleNotFoundError:
    ok = False
sys.exit(0 if ok else 1)
PY
[[ -x "$BIN_FILE" ]] || error "CLI registration failed."

# ------------------------------------------------------------
# Done
# ------------------------------------------------------------

cat <<EOF

======================================================
       OBSIDIAN SHELL INSTALLED SUCCESSFULLY
======================================================

  Application : $APP_DIR
  CLI         : $BIN_FILE
  API config  : $ENV_FILE
  Manual      : man obsh

  Start:        obsh
  Single-shot:  obsh "check my disk usage"
  Dry run:      obsh -n "check running services"
  Update:       re-run this installer
  Remove:       ./install.sh --uninstall

======================================================
EOF
