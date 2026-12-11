#!/bin/bash
# =============================================================================
# Discord Phoenix Lite - All-in-One Installer (Multi-Variant)
# =============================================================================
# Supports Discord variants:
#   - discord        -> ~/.config/discord/
#   - discordcanary  -> ~/.config/discordcanary/
#   - discordptb     -> ~/.config/discordptb/
# inject.so is placed at the root of each config folder.
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}=== Discord Phoenix Lite - All-in-One Installer ===${NC}"
echo ""

# Variant definition: wrapper_name => config_folder
declare -A VARIANT_CONFIG
VARIANT_CONFIG["discord"]="discord"
VARIANT_CONFIG["discord-canary"]="discordcanary"
VARIANT_CONFIG["discord-ptb"]="discordptb"

# Detect which variants are installed
DETECTED=()
for wrapper_name in "${!VARIANT_CONFIG[@]}"; do
    config_folder="${VARIANT_CONFIG[$wrapper_name]}"
    config_dir="$HOME/.config/$config_folder"
    if [ -d "$config_dir" ]; then
        # Check if phoenix-[0-9]* exists inside
        phoenix_found=0
        for dir in "$config_dir"/phoenix-[0-9]*/; do
            if [ -d "$dir" ] && [ -f "$dir/bin/discord-phoenix" ]; then
                phoenix_found=1
                break
            fi
        done
        if [ "$phoenix_found" -eq 1 ]; then
            DETECTED+=("$wrapper_name")
            echo -e "${GREEN}  [FOUND] $wrapper_name -> $config_dir${NC}"
        fi
    fi
done

if [ ${#DETECTED[@]} -eq 0 ]; then
    echo -e "${RED}ERROR: No Discord Phoenix installation found.${NC}"
    echo "Look in: ~/.config/discord/, ~/.config/discordcanary/, ~/.config/discordptb/"
    exit 1
fi

echo ""

# Process each detected variant
for wrapper_name in "${DETECTED[@]}"; do
    config_folder="${VARIANT_CONFIG[$wrapper_name]}"
    CONFIG_DIR="$HOME/.config/$config_folder"
    INJECT_SO="$CONFIG_DIR/inject.so"

    echo -e "${YELLOW}========================================${NC}"
    echo -e "${YELLOW}Processing: $wrapper_name ($config_folder)${NC}"
    echo -e "${YELLOW}========================================${NC}"
    echo ""

    # Find the latest phoenix-[0-9]* directory
    PHOENIX_DIR=""
    for dir in "$CONFIG_DIR"/phoenix-[0-9]*/; do
        if [ -d "$dir" ]; then
            if [ -z "$PHOENIX_DIR" ] || [ "$dir" \> "$PHOENIX_DIR" ]; then
                PHOENIX_DIR="$dir"
            fi
        fi
    done

    BINARY="$PHOENIX_DIR/bin/discord-phoenix"
    CRASH_HANDLER="$PHOENIX_DIR/lib/discord-phoenix/discord-desktop-crash-handler"
    LOCALE_DIR="$PHOENIX_DIR/lib/discord-phoenix/modules/discord_cef-0/discord_cef/locales"
    KRISP_DIR="$PHOENIX_DIR/lib/discord-phoenix"
    SETTINGS="$HOME/.config/$config_folder/settings.json"

    BACKUP_DIR="$CONFIG_DIR/phoenix-lite-backup-$(date +%Y%m%d%H%M%S)"

    echo "[1/5] Checking if $wrapper_name is running..."
    if pgrep -x "discord-phoenix" > /dev/null 2>&1; then
        echo -e "${YELLOW}  WARNING: Discord Phoenix is still running. Close it first.${NC}"
        read -p "  Press Enter to continue..." _
    fi
    echo ""

    echo "[2/5] Creating backup..."
    mkdir -p "$BACKUP_DIR"
    cp -a "$BINARY" "$BACKUP_DIR/discord-phoenix" && echo "  [OK] discord-phoenix"
    cp -a "$CRASH_HANDLER" "$BACKUP_DIR/discord-desktop-crash-handler" && echo "  [OK] discord-desktop-crash-handler"
    cp -a "$SETTINGS" "$BACKUP_DIR/settings.json" && echo "  [OK] settings.json"
    for f in "$LOCALE_DIR"/en-GB_*.pak; do
        [ -f "$f" ] && cp -a "$f" "$BACKUP_DIR/" && echo "  [OK] $(basename "$f")"
    done
    for f in "$KRISP_DIR"/krisp-*.kef; do
        [ -f "$f" ] && cp -a "$f" "$BACKUP_DIR/" && echo "  [OK] $(basename "$f")"
    done
    echo -e "${GREEN}  Backup: $BACKUP_DIR${NC}"
    echo ""

    echo "[3/5] Patching binary telemetry (dc-telemetry.net -> dc-telemetry.off)..."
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
    print(f'  [OK] Patched {count} occurrence(s)')
"
    else
        echo -e "${RED}  [SKIP] python3 not found${NC}"
    fi
    echo ""

    echo "[4/5] Compiling inject.so and removing minor features..."
    if command -v gcc > /dev/null 2>&1; then
        gcc -shared -fPIC -o "$INJECT_SO" "$PROJECT_DIR/src/inject.c" -ldl
        echo "  [OK] inject.so -> $INJECT_SO"
    else
        echo -e "${RED}  [SKIP] gcc not found${NC}"
    fi

    # Compile crash-stub if not yet compiled
    if [ ! -f "$PROJECT_DIR/src/crash-stub" ] && [ -f "$PROJECT_DIR/src/crash-stub.c" ]; then
        echo "  Compiling crash-stub.c..."
        if command -v gcc > /dev/null 2>&1; then
            gcc -static -o "$PROJECT_DIR/src/crash-stub" "$PROJECT_DIR/src/crash-stub.c" -s
            echo "  [OK] crash-stub compiled"
        else
            echo -e "${RED}  [SKIP] gcc not found${NC}"
        fi
    fi

    # Replace crash handler with stub
    if [ -f "$PROJECT_DIR/src/crash-stub" ]; then
        cp "$PROJECT_DIR/src/crash-stub" "$CRASH_HANDLER"
        chmod +x "$CRASH_HANDLER"
        echo "  [OK] Crash handler replaced with stub"
    else
        echo -e "${YELLOW}  [SKIP] crash-stub not available${NC}"
    fi

    # Remove Krisp .kef files
    for f in "$KRISP_DIR"/krisp-*.kef; do
        if [ -f "$f" ]; then
            rm -f "$f"
            echo "  [OK] Deleted: $(basename "$f")"
        fi
    done

    # Detect system language to determine which locales to keep (dynamic all languages)
    # Primary: $LANG environment variable
    # Fallback: `locale` command output
    if [ -n "$LANG" ]; then
        SYSTEM_LANG="$LANG"
    else
        SYSTEM_LANG=$(locale 2>/dev/null | grep '^LANG=' | cut -d= -f2 | tr -d '"')
        if [ -z "$SYSTEM_LANG" ]; then
            SYSTEM_LANG="en_US.UTF-8"
        fi
    fi
    # Get part before dot (encoding), example: id_ID.UTF-8 -> id_ID
    SYSTEM_LOCALE_RAW="${SYSTEM_LANG%%.*}"
    # Replace underscore with hyphen, example: zh_CN -> zh-CN, pt_BR -> pt-BR
    SYSTEM_LOCALE_HYPHEN="${SYSTEM_LOCALE_RAW/_/-}"
    # Get only language code, example: id_ID -> id, zh_CN -> zh
    SYSTEM_LANG_CODE="${SYSTEM_LOCALE_RAW%%_*}"

    # Collect possible Discord locale candidates
    declare -a KEEP_LOCALES=("en-US")  # en-US always kept as fallback

    # Add candidates from system (if not yet present)
    for cand in "$SYSTEM_LOCALE_HYPHEN" "$SYSTEM_LANG_CODE" "$SYSTEM_LOCALE_RAW"; do
        # Avoid duplicates and avoid en-US (already present)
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

    # Check which candidates actually exist as .pak files in locale directory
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

    # Show info
    keep_list=""
    for cand in "${ACTUAL_KEEP[@]}"; do
        keep_list="${keep_list} ${cand}.pak"
    done
    echo "  [INFO] System language: $SYSTEM_LOCALE_RAW -> keeping:$keep_list"

    # Remove locales not in ACTUAL_KEEP
    echo "  Removing unused locales..."
    locale_removed=0
    for f in "$LOCALE_DIR"/*.pak; do
        if [ -f "$f" ]; then
            fname=$(basename "$f")
            locale_code="${fname%%.*}"
            # Check if locale_code exists in ACTUAL_KEEP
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

    echo "[5/5] Applying settings.json..."
    cp "$SETTINGS" "$SETTINGS.bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null || true
    cp "$PROJECT_DIR/configs/settings.json" "$SETTINGS"
    echo "  [OK] settings.json updated"
    echo ""
done

# Create wrappers in ~/.local/bin/ for each detected variant
echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Creating wrappers in ~/.local/bin/${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""

for wrapper_name in "${DETECTED[@]}"; do
    config_folder="${VARIANT_CONFIG[$wrapper_name]}"
    CONFIG_DIR="$HOME/.config/$config_folder"
    INJECT_SO="$CONFIG_DIR/inject.so"
    wrapper_path="$HOME/.local/bin/$wrapper_name"

    mkdir -p "$HOME/.local/bin"

    cat > "$wrapper_path" << WRAPPER
#!/bin/bash
# Discord Phoenix Lite wrapper for $wrapper_name
# Auto-generated by install.sh
# Dynamically finds Phoenix directory (phoenix-[0-9]*) for compatibility after updates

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
    chmod +x "$wrapper_path"
    echo "  [OK] Wrapper -> $wrapper_path"
done

echo ""

# Done
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  INSTALLATION COMPLETE${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "${YELLOW}How to run:${NC}"
for wrapper_name in "${DETECTED[@]}"; do
    echo "  $wrapper_name"
done
echo ""
echo "Each variant has inject.so at its config folder root:"
for wrapper_name in "${DETECTED[@]}"; do
    config_folder="${VARIANT_CONFIG[$wrapper_name]}"
    echo "  $HOME/.config/$config_folder/inject.so"
done
echo ""
echo -e "${YELLOW}Backup:${NC} Each config folder has phoenix-lite-backup-*/"
echo -e "${YELLOW}Revert:${NC} Run scripts/revert.sh to restore originals"
echo ""
echo -e "${RED}Warning:${NC} Each Discord update will overwrite the binary, modifications must be reapplied."