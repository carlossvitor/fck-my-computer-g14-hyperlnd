#!/usr/bin/env bash
set -euo pipefail

action=${1:-launcher}
case "$action" in
    launcher|clipboard|keys|lock)
        if qs ipc -c folio-omarchy call shell "$action"; then exit 0; fi
        case "$action" in
            launcher) exec omarchy menu toggle root ;;
            clipboard) exec omarchy-shell shell toggle omarchy.clipboard ;;
            keys) exec omarchy menu toggle learn.keybindings ;;
            lock) exec omarchy-system-lock ;;
        esac
        ;;
    power)
        if qs ipc -c folio-omarchy call folioPower toggle; then exit 0; fi
        exec omarchy menu toggle system
        ;;
    view)
        if qs ipc -c folio-omarchy call shell view "${2:-next}"; then exit 0; fi
        exec omarchy menu toggle root
        ;;
    *)
        echo "Ação Folio desconhecida: $action" >&2
        exit 2
        ;;
esac
