# Discord Phoenix Lite

Project to make Discord Phoenix (Discord's new desktop client based on Rust) lighter by disabling minor unimportant features and blocking telemetry.

**IMPORTANT:** This project only contains **scripts and source code for modifications**. You must run them on your own Discord Phoenix installation. Do not distribute modified Discord binaries (violates copyright and Discord Terms of Service).

## What is modified

| Modification | Affected file | Saved | Risk |
|--------------|--------------|-------|------|
| Telemetry off (binary patch) | `bin/discord-phoenix` | — | Medium (integrity check) |
| LD_PRELOAD inject telemetry blocker | `src/inject.c` → `inject.so` | — | Medium |
| Krisp noise suppression removed | `lib/discord-phoenix/krisp-*.kef` | ~27 MB | Low (Krisp feature disabled) |
| Unused locales removed | `modules/.../locales/*.pak` | Variable | Low (system language + en-US kept) |
| Crash handler → stub | `lib/discord-phoenix/discord-desktop-crash-handler` | ~7.8 MB | Medium (no crash report) |

**Total disk saved:** ~35 MB + reduced network/CPU load from telemetry.

## Project structure

```
discord-phoenix-lite/
├── README.md              # This guide
├── LICENSE                # MIT License
├── .gitignore             # Git ignore rules
├── install.sh             # All-in-one installer (multi-variant, root)
├── scripts/
│   ├── apply.sh           # Apply modifications step by step
│   └── revert.sh          # Restore originals from backup
├── src/
│   ├── inject.c           # LD_PRELOAD source for telemetry blocking
│   └── crash-stub.c       # Crash handler stub source
├── configs/
│   └── settings.json      # Optimized settings
└── docs/
    └── MODIFICATIONS.md   # Technical details of each modification
```

## How to use

### 1. Clone the project
```bash
git clone https://github.com/sdqfrmnsyh/discord-phoenix-lite.git
cd discord-phoenix-lite
```

### 2. Run the installer
```bash
chmod +x install.sh
./install.sh
```

The installer will automatically detect which Discord variants are installed in `~/.config/`:
- `discord`        → `~/.config/discord/`
- `discordcanary`  → `~/.config/discordcanary/`
- `discordptb`     → `~/.config/discordptb/`

Each variant will:
- Backup original files
- Patch `discord-phoenix` binary (telemetry off)
- Place `inject.so` at config folder root
- Remove Krisp `.kef` (~27 MB)
- Remove unused locales (only system language + en-US kept)
- Replace crash handler with stub (~7.8 MB)
- Create wrapper in `~/.local/bin/`

### System Language Detection
The installer automatically detects system language from the `$LANG` variable. Only locale files for the system language and `en-US` (fallback) are kept. All other languages are removed to save disk space.

Examples:
- System language Indonesian (`id_ID.UTF-8`) → keeps `id.pak` + `en-US.pak`
- System language Japanese (`ja_JP.UTF-8`) → keeps `ja.pak` + `en-US.pak`
- System language English (`en_US.UTF-8`) → keeps `en-US.pak`

### 3. Run Discord Phoenix

After installation, wrappers will be available in `~/.local/bin/`:

```bash
discord-canary   # if you use Discord Canary
discord-ptb      # if you use Discord PTB
discord          # if you use Discord Stable
```

Each wrapper automatically searches for the latest `phoenix-[0-9]*` directory and sets `LD_PRELOAD` to `inject.so`, so telemetry is blocked when Discord runs. Wrappers are compatible after Discord updates (dynamic version detection).

Or run directly via terminal:
```bash
LD_PRELOAD="$HOME/.config/discordcanary/inject.so" \
  /home/modz/.config/discordcanary/phoenix-2.0.101406/bin/discord-phoenix
```

### 4. Restore originals (if error)
```bash
./scripts/revert.sh
```

## Warning

- Each Discord update will overwrite the binary, modifications must be reapplied.
- Modifying the binary violates Discord Terms of Service. Use at your own risk.
- If Discord fails to start after modification, run `./scripts/revert.sh` to restore backups.
- Using a **dump account** is recommended to reduce risk to your main account.

## License

MIT License
