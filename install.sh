#!/usr/bin/env bash
#
# Install the "ccusage Daily Tokens" plasmoid into Plasma 6.
#
# Run from the root of the unpacked package:
#   ./install.sh
#   ./install.sh --test
#   ./install.sh --restart
#
set -euo pipefail

readonly PLUGIN_ID="local.ccusage.daily"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

run_tests=0
skip_ccusage=0
restart=0

usage() {
    cat <<'EOF'
Install the ccusage plasmoid for Plasma 6.

Usage:
  ./install.sh [options]

Options:
  --test                run the logic tests (requires Node.js)
  --skip-ccusage-check  do not check that ccusage is in PATH
  --restart             restart plasma-plasmashell.service after installation
  -h, --help            show this help
EOF
}

for arg in "$@"; do
    case "$arg" in
        --test) run_tests=1 ;;
        --skip-ccusage-check) skip_ccusage=1 ;;
        --restart) restart=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; usage >&2; exit 2 ;;
    esac
done

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

if [[ ! -f "$SCRIPT_DIR/metadata.json" || ! -d "$SCRIPT_DIR/contents/ui" ]]; then
    fail "install.sh must sit in the root of the unpacked package (next to metadata.json)."
fi

command -v kpackagetool6 >/dev/null 2>&1 \
    || fail "kpackagetool6 not found. Plasma 6 and the KPackage tools are required."

if plasma_version="$(plasmashell --version 2>/dev/null)"; then
    printf 'Plasma: %s\n' "$plasma_version"
    if [[ "$plasma_version" =~ ([0-9]+)\. ]]; then
        if (( BASH_REMATCH[1] < 6 )); then
            fail "Plasma 6 is required, found $plasma_version."
        fi
    fi
else
    printf 'Warning: plasmashell not found in PATH, could not check the Plasma version.\n'
fi

if (( skip_ccusage == 0 )); then
    if ! command -v ccusage >/dev/null 2>&1; then
        cat >&2 <<'EOF'
Error: ccusage not found in PATH.

The widget runs the command:
    ccusage daily --json --last 1 -O

Install ccusage, for example:
    npm install -g ccusage

Then make sure the global npm binary directory is in PATH:
    command -v ccusage

If ccusage is installed in a non-standard location, create a symlink:
    ln -s /path/to/ccusage ~/.local/bin/ccusage

To check the widget installation without ccusage run:
    ./install.sh --skip-ccusage-check
EOF
        exit 1
    fi
    ccusage_version="$(ccusage --version 2>/dev/null | head -n 1)"
    ccusage_number="$(printf '%s\n' "$ccusage_version" \
        | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)"
    if [[ -z "$ccusage_number" ]]; then
        printf 'Warning: could not read the ccusage version from %s.\n' \
            "${ccusage_version:-empty output}"
    elif [[ "$(printf '%s\n%s\n' "20.0.0" "$ccusage_number" | sort -V | head -n 1)" != "20.0.0" ]]; then
        printf 'Warning: ccusage %s is older than 20.0.0; the widget will run it but may show wrong data.\n' \
            "$ccusage_number"
    fi
    printf 'ccusage: %s (%s)\n' \
        "$ccusage_version" \
        "$(command -v ccusage)"
fi

if (( run_tests == 0 )); then
    :
elif ! command -v node >/dev/null 2>&1; then
    fail "Node.js not found, cannot run the tests. Run without --test."
else
    printf 'Running logic tests...\n'
    ( cd "$SCRIPT_DIR" && node --test tests/*.test.mjs )
fi

if kpackagetool6 -t Plasma/Applet -l 2>/dev/null | grep -qx "$PLUGIN_ID"; then
    printf 'Updating %s...\n' "$PLUGIN_ID"
    update=1
else
    printf 'Installing %s...\n' "$PLUGIN_ID"
    update=0
fi

# KPackage copies the whole directory, but the package also holds tests and
# documentation. Build a minimal payload for installation: only what
# the plasmoid needs.
payload_dir="$(mktemp -d "${TMPDIR:-/tmp}/plasmoid-ccusage.XXXXXX")"
cleanup() {
    rm -rf "$payload_dir"
}
trap cleanup EXIT
cp "$SCRIPT_DIR/metadata.json" "$payload_dir/"
cp -R "$SCRIPT_DIR/contents" "$payload_dir/"

if (( update == 1 )); then
    kpackagetool6 -t Plasma/Applet -u "$payload_dir"
else
    kpackagetool6 -t Plasma/Applet -i "$payload_dir"
fi

# KDE loads translations from the XDG locale directory, not from inside the
# plasmoid package. Install the catalogs next to the user's other locales.
locale_root="${XDG_DATA_HOME:-$HOME/.local/share}/locale"
if [[ -d "$SCRIPT_DIR/locale" ]]; then
    while IFS= read -r -d '' catalog; do
        relative="${catalog#"$SCRIPT_DIR/locale/"}"
        destination="$locale_root/$relative"
        mkdir -p "$(dirname "$destination")"
        cp "$catalog" "$destination"
    done < <(find "$SCRIPT_DIR/locale" -type f -name '*.mo' -print0)
fi

if (( restart == 1 )); then
    if command -v systemctl >/dev/null 2>&1 \
        && systemctl --user is-active --quiet plasma-plasmashell.service; then
        systemctl --user restart plasma-plasmashell.service
        printf 'plasmashell restarted.\n'
    else
        printf 'The plasma-plasmashell.service unit is not active. Restart Plasma manually.\n'
    fi
fi

cat <<'EOF'

Done.
Add the widget: right-click the panel -> "Add Widgets..." ->
"ccusage Daily Tokens".

If the widget was already added and shows stale data or a placeholder after
the update, restart plasmashell:
    systemctl --user restart plasma-plasmashell.service

Check the source data with:
    ccusage daily --json --last 1 -O
EOF
