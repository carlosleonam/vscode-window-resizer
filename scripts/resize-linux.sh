#!/usr/bin/env bash
set -euo pipefail

W="$1"
H="$2"
X="${3:-50}"
Y="${4:-50}"

# Find Code window; try stable then insiders
WIN_ID=$(wmctrl -lx | awk '/code.Code/ || /code-insiders.code-insiders/ {print $1; exit}')

if [ -z "${WIN_ID:-}" ]; then
    # Try by title fallback
    WIN_ID=$(wmctrl -l | awk '/Visual Studio Code/ {print $1; exit}')
fi

if [ -z "${WIN_ID:-}" ]; then
    echo "Could not find VS Code window." >&2
    exit 1
fi

# Remove maximized flags (vert/horz)
wmctrl -ir "$WIN_ID" -b remove,maximized_vert
wmctrl -ir "$WIN_ID" -b remove,maximized_horz"

# Apply position & size (gravity 0)
# wmctrl -i -r <WIN> -e <G>,<X>,<Y>,<W>,<H>
wmctrl -ir "$WIN_ID" -e "0,${X},${Y},${W},${H}"
