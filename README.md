# 🛠 Obsidian Shell — SysAdmin & Security Copilot

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python](https://img.shields.io/badge/Python-3.9%2B-blue)
![Powered by Gemini](https://img.shields.io/badge/Powered%20by-Gemini-4285F4)

> *Know the command before you run it.*

**Obsidian Shell** (`obsh`) is a dual-mode, autonomous system administration assistant. It features an interactive web dashboard for multimodal log analysis and a native terminal copilot that scans host telemetry to generate, risk-rate and (with your approval) execute OS-tailored remediation commands directly on your machine.

![demo](assets/demo.gif)

---

## 📌 Problem Statement

Debugging broken Linux services, network socket collisions, or missing dependencies usually forces developers into a loop of copying errors, searching the web, and pasting commands. Standard AI wrappers lack context about your specific hardware, OS distribution, and package managers, often hallucinating commands that won't work on your machine (e.g., suggesting `apt` on an Arch system), and they have no idea whether a suggested command is safe to run.

**Obsidian Shell** bridges this gap by acting as an active, environment-aware execution engine with multiple safety layers between the model and your shell.

---

## 🚀 Key Features

| Feature | What it does |
|---|---|
| 💻 **Autonomous Execution Engine** | Writes native bash commands, runs them on your host through `bash -c`, and streams output live, always behind a human-in-the-loop confirmation. |
| 🔍 **Context-Aware Telemetry** | Detects distro (`/etc/os-release`, incl. `ID_LIKE`), architecture, kernel, user, root/sudo status, init system, container status and installed package managers (`pacman`, `yay`, `paru`, `apt`, `dnf`, `zypper`, `apk`, `pipx`, `cargo`, `go`...). Rules are generated per distro family, so Arch gets AUR logic and Debian gets `apt-get`. |
| 🛡 **Three-Layer Safety Model** | The model rates every command low/medium/high, a code-level regex filter hard-blocks catastrophic commands and escalates dangerous ones, and you confirm. The final risk is the higher of the model's and the filter's. |
| 🔁 **Self-Repair Loop** | If a command fails, the redacted output tail goes back to the model so it can diagnose and propose a corrected command (up to 3 rounds, each needing your approval). |
| 🧠 **Conversation Memory** | Follow-ups like *"now do the same for port 9090"* work. History is capped at the last 16 messages. |
| ✏️ **Edit Before Run** | Press `e` at the confirm prompt to tweak the command in an editable line before it executes. |
| ⚡ **Resilient Model Routing** | Priority-ordered `google-genai` fallback chain. Missing models (404) are
