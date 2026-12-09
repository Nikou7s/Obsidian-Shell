# Obsidian Shell demo — render with: vhs demo.tape
Output assets/demo.gif

Set Shell "bash"
Set FontSize 14
Set Width 1400
Set Height 1000
Set Padding 24
Set Theme "Catppuccin Mocha"
Set WindowBar Colorful
Set TypingSpeed 45ms

# --- Off-camera setup: a harmless server on 8080 for the agent to find ---
Hide
Type "python3 -m http.server 8080 >/dev/null 2>&1 &" Enter
Type "clear" Enter
Show

# --- Scene 1: interactive mode + a real fix ---
Type "./obsh" Sleep 400ms Enter
Sleep 2.5s
Type "stop my python web server on port 8080, no sudo needed" Sleep 600ms Enter
Wait+Screen@90s /y\/N/
Sleep 3s
Type "y" Sleep 400ms Enter
Wait+Screen@60s /Completed|Terminated/
Sleep 2.5s
Type "exit" Enter
Sleep 1s

# --- Scene 2: the safety model, in dry-run so nothing ever executes ---
Type "clear" Enter
Type './obsh -n "wipe the disk /dev/sdb"' Sleep 600ms Enter
Wait+Screen@60s /Risk/
Sleep 4s

# --- Off-camera cleanup in case scene 1 didn't kill the server ---
Hide
Type "pkill -f 'http.server 8080'" Enter
