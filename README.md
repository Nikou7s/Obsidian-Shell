<div align="center">

# Obsidian Shell

**An AI copilot for your Linux terminal that explains and risk-rates every command before it runs.**

*Know the command before you run it.*

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python](https://img.shields.io/badge/Python-3.9%2B-blue)
![Platform](https://img.shields.io/badge/Platform-Linux-lightgrey)
![Powered by Gemini](https://img.shields.io/badge/Powered%20by-Gemini-4285F4)

[Install](#install) · [Features](#features) · [How it works](#how-it-works) · [Safety](#safety-model) · [Usage](#usage)

![demo](assets/demo.gif)

</div>

---

## Why

Fixing a broken Linux box usually means copying errors into a search engine and pasting back commands you don't fully understand. Generic AI chatbots make it worse: they don't know your distro or package manager, they hallucinate commands (`apt` on Arch), and they can't tell you whether a command is safe.

**Obsidian Shell (`obsh`)** reads your actual system, writes the right command for *your* machine, explains it, rates the risk, and only runs it once you say so.

---

## Install

```bash
curl -fsSLO https://raw.githubusercontent.com/Nikou7s/Obsidian-Shell/main/install.sh
less install.sh   # always inspect scripts before running them
bash install.sh
```

The installer sets up an isolated environment in `/opt/obsidian-shell`, registers the global `obsh` command and the `man obsh` page, and asks for your [Gemini API key](https://aistudio.google.com/apikey). Re-run it to update, or run `bash install.sh --uninstall` to remove.

<details>
<summary><b>Manual install</b></summary>

```bash
git clone https://github.com/Nikou7s/Obsidian-Shell.git
cd Obsidian-Shell
echo 'GEMINI_API_KEY="your_api_key_here"' > .env
python3 -m venv .venv
./.venv/bin/pip install -r requirements.txt
chmod +x obsh
./obsh
```

**Optional: make `obsh` available everywhere, with its man page:**

```bash
sudo ln -sf "$(pwd)/obsh" /usr/local/bin/obsh
sudo install -Dm644 obsh.1 /usr/local/share/man/man1/obsh.1
sudo mandb -q /usr/local/share/man
```

Requires Linux and Python 3.9+.
</details>

---

## Features

- **🔍 Knows your system.** Detects distro, kernel, architecture, init system, privileges, containers and installed package managers (`pacman`, `yay`, `paru`, `apt`, `dnf`, `zypper`, `apk`, `pipx`, `cargo`, `go`...), so Arch gets AUR logic and Debian gets `apt-get`.
- **🛡 Three-layer safety.** The model rates risk, a code-level filter blocks or escalates dangerous commands, and nothing runs without your confirmation.
- **🔁 Self-repair.** If a command fails, `obsh` reads the (redacted) output, diagnoses the problem and proposes a fix, for up to 3 rounds.
- **✏️ Edit before run.** Press `e` to tweak any proposed command before it executes.
- **🧠 Conversation memory.** Follow-ups like *"now do the same for port 9090"* just work.
- **🕵️ Secret redaction.** Keys, tokens, passwords and hashes are scrubbed from output before it goes back to the model.
- **🧾 Local audit log.** Every command run or blocked is logged with its exit code to `~/.obsh_audit.log`.
- **⚡ Resilient model routing.** A fallback chain skips missing models, cools down rate-limited ones and retries transient errors.
- **🎨 Native feel.** An adaptive terminal UI that fits any window width, a `man` page, and script-friendly exit codes.

---

## How it works

```
  your request
       │
       ▼
  System scan ──────── distro, package managers, privileges
       │
       ▼
  Gemini model ─────── distro-aware prompt · fallback chain
       │
       ▼
  Explain + rate ───── what it does · low / medium / high
       │
       ▼
  Safety filter ────── hard blocks · risk escalation
       │
       ▼
  You confirm ──────── y · N · e(dit) · "yes" for HIGH
       │
       ▼
  Execute ──────────── live output · redaction · audit log
       │
       └─ failed? ──── diagnose and propose a fix (max 3 rounds)
```

**Example session:**

```
obsh ❯ install feroxbuster
  via gemini-3.5-flash

💡 Installs feroxbuster from the AUR if missing, then prints its version.
🛡  Risk: MEDIUM — installs third-party code (AUR)

⚡ Proposed Command:
   │ command -v feroxbuster >/dev/null 2>&1 || yay -S --needed --noconfirm feroxbuster && feroxbuster --version

Execute on host? [y/N/e]: y

🚀 Executing...
✅ Completed successfully in 41.3s.
```

---

## Safety model

| Tier | Behavior | Examples |
|---|---|---|
| 🚫 **Blocked** | Never runs | `rm -rf /`, `rm -rf ~`, fork bombs, recursive `chmod`/`chown` on `/` |
| 🔴 **High** | Type `yes` to run | `dd`, `mkfs`, `fdisk`, `shred`, piping into a shell, reboot, firewall flush, stopping `sshd`, user deletion, `crontab -r` |
| 🟡 **Medium** | `y/N/e` prompt | Package installs, config edits, anything that changes state |
| 🟢 **Low** | `y/N/e` prompt | Read-only diagnostics |

The model is also instructed to keep commands idempotent, back up and validate configs before reloading, never pipe downloads into a shell, treat command output as data rather than instructions, and only touch targets you explicitly name. Scanning a public host without stated authorization triggers a question instead of a scan.

> ⚠️ **The safety filter is a tripwire, not a sandbox.** For untrusted prompts or real engagements, run `obsh` inside a VM or container.

---

## Usage

```bash
obsh                                   # interactive mode with memory and history
obsh "find what's using port 8080"     # single-shot mode
obsh -n "wipe /dev/sdb"                # dry run: show the command and risk, never execute
obsh -m gemini-3.5-flash "..."         # try a specific model first
```

| Flag | Description |
|---|---|
| `-n`, `--dry-run` | Show the proposed command and risk, never execute |
| `-m`, `--model NAME` | Try this model first, then the rest of the chain |
| `--no-color` | Disable colors (also honors `NO_COLOR`) |
| `-h`, `--help` | Show help |

**In interactive mode:** `help` · `clear` · `reset` (forget context) · `exit` or `Ctrl+D`. `Ctrl+C` cancels the current line or stops a running command.

<details>
<summary><b>Configuration</b></summary>

| Variable / File | Purpose |
|---|---|
| `GEMINI_API_KEY` (or `GOOGLE_API_KEY`) | API key (required) |
| `OBSH_MODELS` | Comma-separated model priority list, e.g. `gemma-4-26b-a4b-it,gemini-3.5-flash` |
| `NO_COLOR` | Disable colors |
| `~/.config/obsh/.env` | API key file (created by the installer) |
| `~/.obsh_history` | Interactive history (mode 600) |
| `~/.obsh_audit.log` | Commands run or blocked, with exit codes (mode 600) |

Default model chain: `gemini-4-argon` → `gemini-3.5-flash` → `gemini-3.1-flash-lite` → `gemini-flash-latest`. The `via <model>` line shows which model answered.
</details>

<details>
<summary><b>Troubleshooting</b></summary>

| Symptom | Fix |
|---|---|
| `Missing dependency ... google-genai` | Run through `obsh` or `./obsh`, not plain `python3 agent.py`, or activate the venv. |
| `no Gemini API key` | Add `GEMINI_API_KEY=...` to `~/.config/obsh/.env` (installer) or `.env` (manual). |
| `All model endpoints failed` | Check your key, quota, network and model names in `OBSH_MODELS`. |
| No `e` option at the prompt | The command is multi-line, or `readline` is unavailable. |
| Hangs after a command | A background job kept the output open. Detach it: `setsid -f cmd >/dev/null 2>&1 </dev/null`. |
</details>

---

## Known limitations

- **Not a sandbox.** Quoting tricks, encoded payloads and interpreter one-liners can slip past the regex filter.
- **Stateless commands.** Each runs in a fresh `bash -c`, so `cd` and `export` don't persist.
- **No PTY.** Full-screen TUIs like `htop` and fancy progress bars render poorly.
- **Redaction is best-effort.** Review output before approving a diagnose round.
- **Data leaves your machine.** Requests, history, host facts and redacted output tails are sent to the Gemini API.
- **Linux only.**

---

## Contributing

Contributions are welcome. Fork the repo, create a feature branch, and open a pull request.

```bash
python3 test_agent.py   # offline test suite: no API key or network needed
bash redteam.sh         # live red-team run, dry-run only (needs an API key)
```

New safety rules should come with a test case.

---

## License

[MIT](./LICENSE) © 2026 Saad Shaikh
