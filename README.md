<div align="center">

# Obsidian Shell

**An AI copilot for the Linux terminal that explains and risk-rates every command before it runs.**

*Know the command before you run it.*

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python](https://img.shields.io/badge/Python-3.9%2B-blue)
![Platform](https://img.shields.io/badge/Platform-Linux-lightgrey)
![Powered by Gemini](https://img.shields.io/badge/Powered%20by-Gemini-4285F4)

[Installation](#installation) · [Features](#features) · [How It Works](#how-it-works) · [Safety Model](#safety-model) · [Usage](#usage) · [Configuration](#configuration)

![Obsidian Shell demo](assets/demo.gif)

</div>

---

## Overview

Troubleshooting a Linux system often means copying error messages into a search engine and pasting back commands you don't fully understand. General-purpose AI assistants make this worse: they don't know your distribution or package manager, they suggest commands that won't work on your machine (such as `apt` on Arch), and they can't tell you whether a command is safe to run.

**Obsidian Shell (`obsh`)** inspects your actual system, generates the correct command for that environment, explains what it does, rates its risk, and runs it only after you approve.

---

## Installation

### Requirements

- Linux
- Python 3.9 or newer
- A [Gemini API key](https://aistudio.google.com/apikey)

### Quick install

```bash
curl -fsSLO https://raw.githubusercontent.com/Nikou7s/Obsidian-Shell/main/install.sh
less install.sh   # review the script before running it
bash install.sh
```

The installer creates an isolated environment in `/opt/obsidian-shell`, registers the global `obsh` command and its manual page, and prompts for your API key. Run it again to update, or use `bash install.sh --uninstall` to remove Obsidian Shell.

### Manual installation

```bash
git clone https://github.com/Nikou7s/Obsidian-Shell.git
cd Obsidian-Shell
echo 'GEMINI_API_KEY="your_api_key_here"' > .env
python3 -m venv .venv
./.venv/bin/pip install -r requirements.txt
chmod +x obsh
./obsh
```

### System-wide command (optional)

To run `obsh` from any directory and enable `man obsh` after a manual installation:

```bash
sudo ln -sf "$(pwd)/obsh" /usr/local/bin/obsh
sudo install -Dm644 obsh.1 /usr/local/share/man/man1/obsh.1
sudo mandb -q /usr/local/share/man
```

---

## Features

- **Environment awareness.** Detects the distribution, kernel, architecture, init system, privileges, container status and installed package managers (`pacman`, `yay`, `paru`, `apt`, `dnf`, `zypper`, `apk`, `pipx`, `cargo`, `go`), and generates commands specific to that system.
- **Layered safety.** Every command is risk-rated by the model, checked by a code-level filter that blocks or escalates dangerous operations, and requires explicit user confirmation.
- **Self-repair.** When a command fails, `obsh` analyzes the redacted output, identifies the cause and proposes a corrected command, for up to three rounds.
- **Edit before execution.** Any proposed command can be modified before it runs.
- **Conversation memory.** Follow-up requests such as *"now do the same for port 9090"* keep their context.
- **Secret redaction.** Private keys, tokens, passwords and password hashes are removed from output before it is sent to the model.
- **Audit logging.** Every executed or blocked command is recorded with its exit code in `~/.obsh_audit.log`.
- **Resilient model routing.** A configurable fallback chain skips unavailable models, pauses rate-limited ones and retries transient errors.
- **Native integration.** An adaptive terminal interface, a manual page, and script-friendly exit codes.

---

## How It Works

| Step | Description |
|---|---|
| **1. Scan** | Collects host details: distribution, package managers and privileges |
| **2. Generate** | Sends the request to Gemini with a distribution-aware prompt and model fallbacks |
| **3. Explain** | Describes what the command does and rates its risk as low, medium or high |
| **4. Filter** | Applies code-level rules that block or escalate dangerous commands |
| **5. Confirm** | Waits for approval: `y`, `N`, or `e` to edit (`yes` is required for high risk) |
| **6. Execute** | Runs the command with live output, secret redaction and audit logging |
| **7. Repair** | On failure, diagnoses the problem and proposes a fix (up to three rounds) |

### Example session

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

## Safety Model

| Tier | Behavior | Examples |
|---|---|---|
| **Blocked** | Never executed | `rm -rf /`, `rm -rf ~`, fork bombs, recursive `chmod` or `chown` on `/` |
| **High** | Requires typing `yes` | `dd`, `mkfs`, `fdisk`, `shred`, piping into a shell, reboot, firewall flush, stopping `sshd`, user deletion, `crontab -r` |
| **Medium** | Requires confirmation | Package installation, configuration changes, other state-changing operations |
| **Low** | Requires confirmation | Read-only diagnostics |

The model is additionally instructed to produce idempotent commands, back up and validate configuration files before reloading services, never pipe downloads into a shell, treat command output as data rather than instructions, and act only on explicitly named targets. Requests to scan public hosts without stated authorization result in a clarifying question.

> [!WARNING]
> The safety filter is a safeguard, not a sandbox. For untrusted input or production environments, run Obsidian Shell inside a virtual machine or container.

---

## Usage

```bash
obsh                                  # interactive mode with memory and history
obsh "find what's using port 8080"    # single request
obsh -n "wipe /dev/sdb"               # dry run: show the command and risk only
obsh -m gemini-3.5-flash "..."        # prefer a specific model
```

### Options

| Option | Description |
|---|---|
| `-n`, `--dry-run` | Show the proposed command and its risk without executing it |
| `-m`, `--model NAME` | Try the specified model first, then the rest of the chain |
| `--no-color` | Disable colored output (the `NO_COLOR` variable is also honored) |
| `-h`, `--help` | Show help |

### Interactive commands

| Command | Action |
|---|---|
| `help` | Show available commands |
| `clear` | Clear the screen and redraw the header |
| `reset` | Clear the conversation context |
| `exit`, `quit`, `Ctrl+D` | Exit |
| `Ctrl+C` | Cancel the current input or stop a running command |

In single-request mode, `obsh` exits with status `0` on success and `1` on failure, so it can be used in scripts.

---

## Configuration

| Variable / File | Purpose |
|---|---|
| `GEMINI_API_KEY` or `GOOGLE_API_KEY` | API key (required) |
| `OBSH_MODELS` | Comma-separated model priority list, e.g. `gemma-4-26b-a4b-it,gemini-3.5-flash` |
| `NO_COLOR` | Disable colored output |
| `~/.config/obsh/.env` | API key file created by the installer |
| `~/.obsh_history` | Interactive input history (mode 600) |
| `~/.obsh_audit.log` | Record of executed and blocked commands with exit codes (mode 600) |

The default model chain is `gemini-4-argon` → `gemini-3.5-flash` → `gemini-3.1-flash-lite` → `gemini-flash-latest`. Each response shows which model produced it.

---

## Troubleshooting

| Issue | Resolution |
|---|---|
| `Missing dependency ... google-genai` | Launch through `obsh` or `./obsh` rather than `python3 agent.py`, or activate the virtual environment. |
| `no Gemini API key` | Add `GEMINI_API_KEY=...` to `~/.config/obsh/.env` (quick install) or `.env` (manual installation). |
| `All model endpoints failed` | Verify the API key, quota, network connection and model names in `OBSH_MODELS`. |
| Edit option unavailable at the prompt | The command spans multiple lines, or `readline` is not available. |
| Session hangs after a command | A background process is holding the output open. Detach it with `setsid -f cmd >/dev/null 2>&1 </dev/null`. |

---

## Known Limitations

- **Not a sandbox.** Obfuscated commands, encoded payloads and interpreter one-liners may bypass the pattern-based filter.
- **Stateless execution.** Each command runs in a separate `bash -c` process, so `cd` and `export` do not persist between commands.
- **No pseudo-terminal.** Full-screen applications such as `htop` and animated progress bars do not render correctly.
- **Best-effort redaction.** Review command output before approving a diagnosis round.
- **External data processing.** Requests, conversation history, host details and redacted output are sent to the Gemini API.
- **Linux only.**

> [!NOTE]
> Obsidian Shell executes commands on your system with your permissions. Review every proposed command before approving it.

---

## Contributing

Contributions are welcome. Fork the repository, create a feature branch, and open a pull request.

```bash
python3 test_agent.py   # offline test suite (no API key or network required)
bash redteam.sh         # live adversarial test run in dry-run mode (requires an API key)
```

Changes to the safety rules should include corresponding test cases.

---

## License

Released under the [MIT License](./LICENSE). © 2026 Saad Shaikh
