#!/usr/bin/env bash
set -euo pipefail

# Monitor settings can restart Omarchy's shell after the config file changes.
# Re-assert the active theme's bar state once the new shell has settled.
sleep 2
"$HOME/.config/omarchy/folio/theme-bar.sh"
sleep 3
"$HOME/.config/omarchy/folio/theme-bar.sh"
