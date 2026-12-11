#!/bin/bash
# =============================================================================
# Discord Phoenix Lite - Apply Modifications (Step-by-Step)
# =============================================================================
# This script applies modifications to the local Discord Phoenix installation.
# Make sure Discord is CLOSED before running this script.
# inject.so is placed at the config folder root (e.g. ~/.config/discordcanary/inject.so)
# =============================================================================

set -e

CONFIG_DIR="$HOME/.config/discordcanary"
PHOENIX_DIR=""
for dir in "$CONFIG_DIR"/phoenix-[0-9]*/; do
    if [ -d "$dir" ]; then
        if [ -z "$PHOENIX_DIR" ] || [ "$dir" \> "$PHOENIX_DIR" ]; then
            PHOENIX_DIR="$dir"
        fi
    fi
done

if [ -z "$PHOENIX_DIR" ]; then
    echo "ERROR: Directory phoenix-[0-9]* not found in $CONFIG_DIR"
    exit 1
fi

BINARY="$PHOENIX_DIR/bin/discord-phoenix"
CRASH_HANDLER="$PHOENIX_DIR/lib/discord-phoenix/discord-desktop-crash-handler"
LOCALE_DIR="$PHOENIX_DIR/lib/discord-phoenix/modules/discord_cef-0/discord_cef/locales"
KRISP_DIR="$PHOENIX_DIR/lib/discord-phoenix"
SETTINGS="$CONFIG_DIR/settings.json"
INJECT_SO="$CONFIG_DIR/inject.so"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

BACKUP_DIR="$CONFIG_DIR/phoenix-lite-backup-$(date +%Y%m%d%H%M%S)"

echo "=== Discord Phoenix Lite - Apply Modifications ==="
echo ""
echo "Target: $PHOENIX_DIR"
echo ""

# Backup function
backup_file() {
    local src="$1"
    if [ -f "$src" ] && [ ! -f "$BACKUP_DIR/$(basename "$src")" ]; then
        mkdir -p "$BACKUP_DIR"
        cp -a "$src" "$BACKUP_DIR/"
        echo "[BACKUP] $src -> $BACKUP_DIR/"
    fi
}

# Check if Discord is running
if pgrep -x "discord-phoenix" > /dev/null 2>&1; then
    echo "ERROR: Discord Phoenix is still running. Close it first before running this script."
    exit 1
fi

# 1. Backup all files that will be changed
echo "[1/6] Creating backup..."
backup_file "$BINARY"
backup_file "$CRASH_HANDLER"
backup_file "$SETTINGS"
for f in "$LOCALE_DIR"/en-GB_*.pak; do
    [ -f "$f" ] && backup_file "$f"
done
for f in "$KRISP_DIR"/krisp-*.kef; do
    [ -f "$f" ] && backup_file "$f"
done
echo ""

# 2. Patch binary telemetry
echo "[2/6] Disabling telemetry (dc-telemetry.net -> dc-telemetry.off)..."
if command -v python3 > /dev/null 2>&1; then
    python3 -c "
old = b'dc-telemetry.net'
new = b'dc-telemetry.off'
with open('$BINARY', 'r+b') as f:
    data = f.read()
    count = data.count(old)
    data = data.replace(old, new)
    f.seek(0)
    f.write(data)
    f.truncate()
    print(f'Patched {count} occurrence(s)')
"
else
    echo "python3 not found, skipping binary patch"
fi
echo ""

# 3. Remove Krisp .kef files
echo "[3/6] Removing Krisp noise suppression models..."
for f in "$KRISP_DIR"/krisp-*.kef; do
    if [ -f "$f" ]; then
        rm -f "$f"
        echo "  Deleted: $(basename "$f")"
    fi
done
echo ""

# 4. Detect system language and remove unused locales (dynamic all languages)
echo "[4/6] Detecting system language and removing unused locales..."

# Detect system language: primary $LANG, fallback `locale` command
if [ -n "$LANG" ]; then
    SYSTEM_LANG="$LANG"
else
    SYSTEM_LANG=$(locale 2>/dev/null | grep '^LANG=' | cut -d= -f2 | tr -d '"')
    if [ -z "$SYSTEM_LANG" ]; then
        SYSTEM_LANG="en_US.UTF-8"
    fi
fi
SYSTEM_LOCALE_RAW="${SYSTEM_LANG%%.*}"
SYSTEM_LOCALE_HYPHEN="${SYSTEM_LOCALE_RAW/_/-}"
SYSTEM_LANG_CODE="${SYSTEM_LOCALE_RAW%%_*}"

# Collect possible Discord locale candidates
declare -a KEEP_LOCALES=("en-US")

for cand in "$SYSTEM_LOCALE_HYPHEN" "$SYSTEM_LANG_CODE" "$SYSTEM_LOCALE_RAW"; do
    if [ "$cand" != "en-US" ]; then
        found=0
        for existing in "${KEEP_LOCALES[@]}"; do
            if [ "$existing" = "$cand" ]; then
                found=1
                break
            fi
        done
        if [ "$found" -eq 0 ]; then
            KEEP_LOCALES+=("$cand")
        fi
    fi
done

# Check which candidates actually exist as .pak files
declare -a ACTUAL_KEEP=("en-US")
for cand in "${KEEP_LOCALES[@]}"; do
    # Avoid duplicate en-US
    if [ "$cand" = "en-US" ]; then
        continue
    fi
    if [ -f "$LOCALE_DIR/${cand}.pak" ]; then
        # Check for duplicates in ACTUAL_KEEP
        found=0
        for existing in "${ACTUAL_KEEP[@]}"; do
            if [ "$existing" = "$cand" ]; then
                found=1
                break
            fi
        done
        if [ "$found" -eq 0 ]; then
            ACTUAL_KEEP+=("$cand")
        fi
    fi
done

keep_list=""
for cand in "${ACTUAL_KEEP[@]}"; do
    keep_list="${keep_list} ${cand}.pak"
done
echo "  [INFO] System language: $SYSTEM_LOCALE_RAW -> keeping:$keep_list"

locale_removed=0
for f in "$LOCALE_DIR"/*.pak; do
    if [ -f "$f" ]; then
        fname=$(basename "$f")
        locale_code="${fname%%.*}"
        keep_it=0
        for existing in "${ACTUAL_KEEP[@]}"; do
            if [ "$existing" = "$locale_code" ]; then
                keep_it=1
                break
            fi
        done
        if [ "$keep_it" -eq 0 ]; then
            rm -f "$f"
            locale_removed=$((locale_removed + 1))
        fi
    fi
done
echo "  [OK] $locale_removed locale file(s) removed"
echo ""

# 5. Replace crash handler with stub
echo "[5/6] Replacing crash handler with stub..."
if [ ! -f "$PROJECT_DIR/src/crash-stub" ] && [ -f "$PROJECT_DIR/src/crash-stub.c" ]; then
    echo "  Compiling crash-stub.c..."
    if command -v gcc > /dev/null 2>&1; then
        gcc -static -o "$PROJECT_DIR/src/crash-stub" "$PROJECT_DIR/src/crash-stub.c" -s
        echo "  [OK] crash-stub compiled"
    else
        echo "  gcc not found, skipping crash-stub compilation"
    fi
fi

if [ -f "$PROJECT_DIR/src/crash-stub" ]; then
    cp "$PROJECT_DIR/src/crash-stub" "$CRASH_HANDLER"
    chmod +x "$CRASH_HANDLER"
    echo "  Crash handler replaced with stub"
else
    echo "  crash-stub not available, skipping"
fi
echo ""

# 6. Compile inject.so at config folder root
echo "[6/6] Compiling LD_PRELOAD inject for telemetry blocking..."
if command -v gcc > /dev/null 2>&1; then
    gcc -shared -fPIC -o "$INJECT_SO" "$PROJECT_DIR/src/inject.c" -ldl
    echo "  Compiled inject.so -> $INJECT_SO"
else
    echo "  gcc not found, skipping inject.so compilation"
fi

# Create wrapper in ~/.local/bin/
mkdir -p "$HOME/.local/bin"
WRAPPER="$HOME/.local/bin/discord-canary"
cat > "$WRAPPER" << WRAPPER
#!/bin/bash
# Discord Phoenix Lite wrapper for discord-canary
# Auto-generated by apply.sh

INJECT_SO="$INJECT_SO"
CONFIG_DIR="$CONFIG_DIR"

# Find latest phoenix-[0-9]* directory
PHOENIX_DIR=""
for dir in "\$CONFIG_DIR"/phoenix-[0-9]*/; do
    if [ -d "\$dir" ]; then
        if [ -z "\$PHOENIX_DIR" ] || [ "\$dir" \> "\$PHOENIX_DIR" ]; then
            PHOENIX_DIR="\$dir"
        fi
    fi
done

if [ -z "\$PHOENIX_DIR" ]; then
    echo "ERROR: Directory phoenix-[0-9]* not found in \$CONFIG_DIR"
    exit 1
fi

PHOENIX_BIN="\$PHOENIX_DIR/bin/discord-phoenix"

if [ ! -f "\$INJECT_SO" ]; then
    echo "ERROR: inject.so not found at \$INJECT_SO"
    exit 1
fi

if [ ! -f "\$PHOENIX_BIN" ]; then
    echo "ERROR: Discord Phoenix binary not found at \$PHOENIX_BIN"
    exit 1
fi

exec env LD_PRELOAD="\$INJECT_SO" "\$PHOENIX_BIN" "\$@"
WRAPPER
chmod +x "$WRAPPER"
echo "  Wrapper created: $WRAPPER"
echo ""

echo ""
echo "=== Complete ==="
echo "Backup saved at: $BACKUP_DIR"
echo "Inject at: $INJECT_SO"
echo "Wrapper: $WRAPPER"
echo ""
echo "To restore originals, run: ./scripts/revert.sh"