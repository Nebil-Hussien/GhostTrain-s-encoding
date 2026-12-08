#!/usr/bin/env bash
# tools/setup.sh -- one-time setup on a fresh Debian/Ubuntu/Kali machine (needs sudo and internet).
# NOT run in the sandbox where this was written (it cannot reach astral.sh), so read it before you run it.
set -e
TOOLKIT_DIR="${TOOLKIT_DIR:-$HOME/projects/GhostTrain-s}"
sudo apt-get update -y && sudo apt-get install -y git curl
command -v uv >/dev/null || { curl -LsSf https://astral.sh/uv/install.sh | sh; export PATH="$HOME/.local/bin:$PATH"; }
rm -rf "$HOME/gt-env"; uv venv --python 3.12 "$HOME/gt-env"      # the toolkit needs Python 3.11 or 3.12
. "$HOME/gt-env/bin/activate"
( cd "$TOOLKIT_DIR" && uv pip install -e . )                      # installs flatland-rl and clingo too
printf '#!/bin/sh\nexec python3 -m clingo "$@"\n' > "$HOME/gt-env/bin/clingo"; chmod +x "$HOME/gt-env/bin/clingo"
echo "ready: run '. ~/gt-env/bin/activate' in every new terminal"; flaspland --help | head -1
