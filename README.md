<div align="center">

# Obsidian Shell

**An AI copilot for the Linux terminal that turns plain English into safe, step-by-step commands, and explains every part before it runs.**

*Know the command before you run it.*

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python](https://img.shields.io/badge/Python-3.9%2B-blue)
![Platform](https://img.shields.io/badge/Platform-Linux-lightgrey)
![Powered by Gemini](https://img.shields.io/badge/Powered%20by-Gemini-4285F4)

[Installation](#installation) · [Features](#features) · [How It Works](#how-it-works) · [Beginner vs Expert](#beginner-and-expert-modes) · [Safety Model](#safety-model) · [Usage](#usage) · [Configuration](#configuration)

![Obsidian Shell demo](assets/demo.gif)

</div>

---

## Overview

Linux is powerful, but the terminal is hard to learn. Beginners copy commands from the internet without knowing what they do. General-purpose AI assistants suggest commands that don't fit the machine (`apt` on Arch, tools that aren't installed), and nothing tells you whether a command is safe.

**Obsidian Shell (`obsh`)** reads your actual system first. You describe a task in plain English, and it:

1. builds a short **plan** of simple, one-line commands,
2. **explains every word and flag** of each command,
3. **checks** that the programs exist and rates the risk of each step,
4. runs a step **only after you approve it**, and helps fix it if it fails.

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

The installer sets up an isolated Python environment, registers the global `obsh` command and its manual page, and asks for your API key (saved to `~/.config/obsh/.env`).

| Installer option | What it does |
|---|---|
| `--system` | Install for all users in `/opt/obsidian-shell` (needs sudo) |
| `--user` | Install for your account only, no sudo needed |
| `--dir PATH` | Install into a folder of your choice |
| `--yes` | Accept the defaults without asking |
| `--uninstall` | Remove Obsidian Shell |

Run the installer again at any time to update.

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

To run `obsh` from any folder and enable `man obsh` after a manual installation:

```bash
sudo ln -sf "$(pwd)/obsh" /usr/local/bin/obsh
sudo install -Dm644 obsh.1 /usr/local/share/man/man1/obsh.1
sudo mandb -q /usr/local/share/man
```

---

## Features

### Learn as you go
- **Beginner mode (default).** Tasks are split into 1–4 short steps, one simple command each. No long `&&` chains, guards or redirects.
- **Every part explained.** Each command is shown with a plain-English meaning for every word and flag (`sudo` → run as administrator).
- **Explain on demand.** Press `?` at any step for a fuller breakdown and a one-line summary.
- **Expert mode.** Compact, idempotent one-liners for experienced users. Switch any time with `expert` / `beginner`.

### Knows your machine
- **Environment scan.** Detects distribution, kernel, architecture, init system, privileges, container status and package managers (`pacman`, `yay`, `paru`, `apt`, `dnf`, `zypper`, `apk`, `flatpak`, `snap`, `pipx`, `cargo`, `go`).
- **Installed-tool awareness.** Tells the model which common tools exist on *this* system (for example, whether `checkupdates`, `netstat` or `nmap` are installed).
- **Pre-run program check.** Before a step runs, the code confirms every program in it exists. If one is missing, the step is not run and a working alternative is requested automatically.
- **Folder-aware steps.** A `cd` in one step carries over to the next, and the prompt shows the current folder.

### Safe by design
- **Code-level safety filter.** Blocks destructive commands outright and escalates dangerous ones, independent of the AI.
- **Risk rating on every step.** LOW, MEDIUM or HIGH. HIGH requires typing `yes`.
- **You approve every step.** `y` to run, `n` to stop, `e` to edit first.
- **Secret redaction.** Private keys, tokens, passwords and password hashes are removed from command output before it is sent to the model.
- **Audit log.** Every executed or blocked command is recorded with its exit code.
- **Sudo once.** `obsh --sudo` asks for your password once and keeps sudo ready for the session, then locks it again on exit. Obsidian Shell itself never needs to run as root.

### Fast and reliable
- **Streaming answers.** The summary appears while the rest of the plan is still being written.
- **Low thinking effort by default** for quick answers on simple tasks (adjustable).
- **Connection warm-up** while you type your first request.
- **Self-repair.** When a step fails, `obsh` can diagnose the redacted output and propose a fix (up to three rounds).
- **Resilient model routing.** Skips unavailable models, pauses rate-limited ones and retries transient errors.
- **Conversation memory.** Follow-ups such as *"now do the same for port 9090"* keep their context.

---

## How It Works

| Step | Description |
|---|---|
| **1. Scan** | Collects host details: distribution, package managers, installed tools and privileges |
| **2. Generate** | Sends the request, system details and current folder to Gemini |
| **3. Explain** | Returns a plan of steps, each with its own risk level and a word-by-word explanation |
| **4. Check** | Confirms the programs exist, then applies code-level rules that block or escalate dangerous commands |
| **5. Confirm** | Waits for approval: `y`, `n`, `e` to edit, `?` to explain (`yes` is required for high risk) |
| **6. Execute** | Runs the step with live output, secret redaction and audit logging |
| **7. Repair** | On failure, diagnoses the problem and proposes a fix (up to three rounds) |

### Example session (beginner mode)

```
obsh ~ ❯ install feroxbuster

  ✦ Installs feroxbuster, a tool that finds hidden folders on websites, and checks that it works.
  via gemini-3.5-flash · 2.4s

  PLAN · 2 STEPS
   1  Install feroxbuster from the AUR
   2  Check that feroxbuster works

  STEP 1/2 ▰▱ Install feroxbuster from the AUR
  MEDIUM  installs third-party code from the AUR
   $ yay -S --needed --noconfirm feroxbuster
     yay           the AUR helper
     -S            install a package
     --needed      skip it if already installed
     --noconfirm   don't ask questions
     feroxbuster   the program to install

  Run this? [y]es / [n]o / [e]dit / [?] explain: y

  ▶ Running (Ctrl+C to stop)
  ...
  DONE  finished in 38.2s
```

---

## Beginner and Expert Modes

The same request, *"install nmap"* on Ubuntu:

| Beginner mode (default) | Expert mode (`obsh --expert`) |
|---|---|
| `sudo apt-get update` | `command -v nmap >/dev/null 2>&1 \|\| (sudo apt-get update && sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y nmap) && nmap --version \| head -n1` |
| `sudo apt-get install -y nmap` | |
| `nmap --version` | |
| Three steps, each explained and approved separately | One idempotent chain, approved once |

---

## Safety Model

| Tier | Behavior | Examples |
|---|---|---|
| **Blocked** | Never executed | `rm -rf /`, `rm -rf ~` (quoted or not), `find / -delete`, fork bombs, recursive `chmod`/`chown` on `/` |
| **High** | Requires typing `yes` | `dd`, `mkfs`, `fdisk`, `shred`, piping into a shell, reboot, firewall flush, stopping `sshd` or the network, user deletion, `crontab -r`, overwriting `/etc/passwd` or `/etc/sudoers`, recursive permission changes on system folders, bulk `find … -delete` |
| **Medium** | Requires confirmation | Package installation, configuration changes, other state-changing operations |
| **Low** | Requires confirmation | Read-only diagnostics |

The code-level filter can only **raise** a step's risk, never lower it. The model is additionally instructed to keep changes small, back up and validate configuration files, never pipe downloads into a shell, treat command output as data rather than instructions, and act only on explicitly named targets. Requests to scan public hosts without stated authorization result in a clarifying question.

> [!WARNING]
> The safety filter is a safeguard, not a sandbox. For untrusted input or production environments, run Obsidian Shell inside a virtual machine or container.

---

## Usage

```bash
obsh                                   # interactive mode (beginner mode by default)
obsh "find what's using port 8080"     # single request
obsh -n "wipe /dev/sdb"                # dry run: show the plan and risk only
obsh --expert                          # compact one-liners
obsh --sudo                            # enter your sudo password once for the session
obsh -m gemini-4-argon "..."           # prefer a specific model
```

### Options

| Option | Description |
|---|---|
| `-n`, `--dry-run` | Show the proposed steps and their risk without executing anything |
| `-b`, `--beginner` | Simple step-by-step commands with explanations (default) |
| `-e`, `--expert` | Compact one-line commands for experienced users |
| `-s`, `--sudo` | Ask for the sudo password once; steps won't stop to ask |
| `-m`, `--model NAME` | Try the specified model first, then the rest of the chain |
| `--plain` | Plain loading indicator without rotating messages |
| `--no-color` | Disable colored output (`NO_COLOR` is also honored) |
| `-h`, `--help` | Show help |

### Interactive commands

| Command | Action |
|---|---|
| `help` | Show available commands |
| `beginner` / `expert` | Switch mode (clears the conversation context) |
| `clear` | Clear the screen and redraw the header |
| `reset` | Clear the conversation context |
| `exit`, `quit`, `Ctrl+D` | Exit |
| `Ctrl+C` | Cancel the current input or stop a running command |

### At each step

| Key | Action |
|---|---|
| `y` | Run this step (`yes` for HIGH risk) |
| `n` | Stop the plan |
| `e` | Edit the command before running it |
| `?` | Explain the command part by part |

In single-request mode, `obsh` exits with status `0` on success and `1` on failure, so it can be used in scripts.

---

## Configuration

| Variable / File | Purpose |
|---|---|
| `GEMINI_API_KEY` or `GOOGLE_API_KEY` | API key (required) |
| `OBSH_MODELS` | Comma-separated model priority list |
| `OBSH_MODE` | `expert` to start in expert mode |
| `OBSH_THINKING` | Model thinking effort: `low` (default, fastest), `medium`, `high`, or `default` |
| `OBSH_SUDO=1` | Same as `--sudo` on every start |
| `OBSH_FUN=0` | Same as `--plain` |
| `NO_COLOR` | Disable colored output |
| `~/.config/obsh/.env` | API key file created by the installer |
| `~/.obsh_history` | Interactive input history (mode 600) |
| `~/.obsh_audit.log` | Record of executed and blocked commands with exit codes (mode 600) |

The default model chain is `gemini-3.5-flash` → `gemini-4-argon` → `gemini-3.1-flash-lite` → `gemini-flash-latest`. Each answer shows which model produced it and how long it took.

---

## Troubleshooting

| Issue | Resolution |
|---|---|
| `Missing dependency ... google-genai` | Launch through `obsh` or `./obsh` rather than `python3 agent.py`, or activate the virtual environment. |
| `no Gemini API key` | Add `GEMINI_API_KEY=...` to `~/.config/obsh/.env` (quick install) or `.env` (manual installation). |
| `GEMINI_API_KEY is not set` when using `sudo obsh` | `sudo` hides your environment. Use `obsh --sudo` instead, or `sudo -E obsh`. |
| `NOT INSTALLED` on a step | The step needed a program your system doesn't have. Obsidian Shell asks for an alternative automatically; you can also install the program yourself. |
| Answers feel slow | Check the time shown after each answer. Try another model with `-m`, or keep `OBSH_THINKING=low`. |
| Answers are wrong on hard tasks | Raise the effort with `OBSH_THINKING=medium`. |
| `All model endpoints failed` | Verify the API key, quota, network connection and model names in `OBSH_MODELS`. |
| Edit option unavailable | The command spans multiple lines, or `readline` is not available. |
| Session hangs after a command | A background process is holding the output open. Detach it with `setsid -f cmd >/dev/null 2>&1 </dev/null`. |

---

## Known Limitations

- **Not a sandbox.** Obfuscated commands, encoded payloads and interpreter one-liners may bypass the pattern-based filter.
- **Separate processes.** Each step runs in its own `bash -c` process. The working folder carries over between steps, but `export`ed variables do not.
- **No pseudo-terminal.** Full-screen applications such as `htop` and animated progress bars do not render correctly.
- **Best-effort checks.** The program check and secret redaction cover common cases; review output before approving a diagnosis round.
- **External data processing.** Requests, conversation history, host details (including the list of installed tools and the current folder) and redacted output are sent to the Gemini API.
- **Linux only.**

> [!NOTE]
> Obsidian Shell executes commands on your system with your permissions. Review every proposed command before approving it.

---

## Contributing

Contributions are welcome. Fork the repository, create a feature branch, and open a pull request. Changes to the safety rules should include examples of commands that must be blocked and commands that must stay allowed.

---

## License

Released under the [MIT License](./LICENSE). © 2026 Saad Shaikh
