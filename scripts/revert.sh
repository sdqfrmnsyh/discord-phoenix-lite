#!/bin/bash
# =============================================================================
# Discord Phoenix Lite - Revert Modifications
# =============================================================================
# Restore all files to their original versions from backup.
# =============================================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "=== Discord Phoenix Lite - Revert Modifications ==="
echo ""

# Find all backups that exist in various config folders
BACKUP_DIRS=()
for config_folder in discord discordcanary discordptb; do
    config_dir="$HOME/.config/$config_folder"
    if [ -d "$config_dir" ]; then
        backup=$(ls -dt "$config_dir"/phoenix-lite-backup-* 2>/dev/null | head -1)
        if [ -n "$backup" ]; then
            BACKUP_DIRS+=("$backup")
        fi
    fi
done

if [ ${#BACKUP_DIRS[@]} -eq 0 ]; then
    echo "ERROR: No backup found."
    echo "Look in: ~/.config/*/phoenix-lite-backup-*"
    exit 1
fi

for BACKUP_DIR in "${BACKUP_DIRS[@]}"; do
    echo -e "${YELLOW}Using backup: $BACKUP_DIR${NC}"

    # Determine PHOENIX_DIR from backup location
    # Backup is at ~/.config/<variant>/phoenix-lite-backup-<timestamp>/
    CONFIG_DIR="$(dirname "$BACKUP_DIR")"
    PHOENIX_DIR=""
    for dir in "$CONFIG_DIR"/phoenix-[0-9]*/; do
        if [ -d "$dir" ]; then
            if [ -z "$PHOENIX_DIR" ] || [ "$dir" \> "$PHOENIX_DIR" ]; then
                PHOENIX_DIR="$dir"
            fi
        fi
    done

    if [ -z "$PHOENIX_DIR" ]; then
        echo -e "${RED}  [SKIP] Cannot find phoenix-[0-9]* in $CONFIG_DIR${NC}"
        continue
    fi

    echo "  Config: $CONFIG_DIR"
    echo "  Phoenix: $PHOENIX_DIR"
    echo ""

    # Remove inject.so from config root if it exists
    INJECT_SO="$CONFIG_DIR/inject.so"
    if [ -f "$INJECT_SO" ]; then
        rm -f "$INJECT_SO"
        echo "  [REMOVE] inject.so removed from $CONFIG_DIR"
    fi

    # Remove wrapper from ~/.local/bin/
    variant_name=""
    case "$CONFIG_DIR" in
        */discordcanary) variant_name="discord-canary" ;;
        */discordptb) variant_name="discord-ptb" ;;
        */discord) variant_name="discord" ;;
    esac
    if [ -n "$variant_name" ] && [ -f "$HOME/.local/bin/$variant_name" ]; then
        rm -f "$HOME/.local/bin/$variant_name"
        echo "  [REMOVE] Wrapper removed: $HOME/.local/bin/$variant_name"
    fi

    echo ""

    # Restore each file from backup
    for f in "$BACKUP_DIR"/*; do
        fname=$(basename "$f")
        case "$fname" in
            discord-phoenix)
                cp -a "$f" "$PHOENIX_DIR/bin/discord-phoenix"
                echo "  [RESTORE] bin/discord-phoenix"
                ;;
            discord-desktop-crash-handler)
                cp -a "$f" "$PHOENIX_DIR/lib/discord-phoenix/discord-desktop-crash-handler"
                echo "  [RESTORE] lib/discord-phoenix/discord-desktop-crash-handler"
                ;;
            settings.json)
                cp -a "$f" "$CONFIG_DIR/settings.json"
                echo "  [RESTORE] settings.json"
                ;;
            en-GB_*.pak)
                cp -a "$f" "$PHOENIX_DIR/lib/discord-phoenix/modules/discord_cef-0/discord_cef/locales/"
                echo "  [RESTORE] locales/$fname"
                ;;
            krisp-*.kef)
                cp -a "$f" "$PHOENIX_DIR/lib/discord-phoenix/"
                echo "  [RESTORE] krisp/$fname"
                ;;
        esac
    done
    echo ""
done

echo -e "${GREEN}=== Complete. All files restored to originals. ===${NC}"