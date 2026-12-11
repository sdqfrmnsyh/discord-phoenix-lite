# Discord Phoenix Lite

Project untuk membuat Discord Phoenix (client desktop baru Discord berbasis Rust) lebih ringan dengan mematikan fitur minor yang tidak penting dan memblokir telemetry.

**PENTING:** Project ini hanya berisi **skrip dan source code modifikasi**. Kamu harus menjalankannya pada installation Discord Phoenix milik sendiri. Jangan mendistribusikan binary Discord yang sudah dimodifikasi (melanggar hak cipta dan Discord Terms of Service).

## Apa yang diubah

| Modifikasi | File yang terpengaruh | Hemat | Risiko |
|------------|----------------------|-------|--------|
| Telemetry off (binary patch) | `bin/discord-phoenix` | — | Sedang (integrity check) |
| LD_PRELOAD inject telemetry blocker | `src/inject.c` → `inject.so` | — | Sedang |
| Krisp noise suppression dihapus | `lib/discord-phoenix/krisp-*.kef` | ~27 MB | Rendah (fitur Krisp mati) |
| Locale yang tidak digunakan dihapus | `modules/.../locales/*.pak` | Variabel | Hanya bahasa sistem + en-US yang dipertahankan |
| Crash handler → stub | `lib/discord-phoenix/discord-desktop-crash-handler` | ~7.8 MB | Sedang (tidak ada crash report) |

**Total hemat disk:** ~35 MB + kurangi beban jaringan/CPU dari telemetry.

## Struktur project

```
discord-phoenix-lite/
├── README.md              # Panduan penggunaan (file ini)
├── LICENSE                # Lisensi MIT
├── .gitignore             # File yang diabaikan git
├── install.sh             # All-in-one installer (multi-variant, di root)
├── scripts/
│   ├── apply.sh           # Terapkan modifikasi langkah demi langkah
│   └── revert.sh          # Kembalikan ke asli dari backup
├── src/
│   ├── inject.c           # Source LD_PRELOAD untuk blokir telemetry
│   └── crash-stub.c       # Source crash handler stub (772 KB, exit(0))
├── configs/
│   └── settings.json      # Contoh settings.json dioptimasi
└── docs/
    └── MODIFICATIONS.md   # Detail teknis setiap modifikasi
```

## Cara pakai

### 1. Clone project
```bash
git clone https://github.com/USERNAME/discord-phoenix-lite.git
cd discord-phoenix-lite
```

### 2. Jalankan installer
```bash
chmod +x install.sh
./install.sh
```

Installer akan otomatis mendeteksi variant Discord yang terpasang di `~/.config/`:
- `discord`        → `~/.config/discord/`
- `discordcanary`  → `~/.config/discordcanary/`
- `discordptb`     → `~/.config/discordptb/`

Setiap variant akan:
- Dibuat backup file asli
- Binary `discord-phoenix` di-patch (telemetry off)
- `inject.so` ditempatkan di root folder config
- Krisp `.kef` dihapus (~27 MB)
- Locale yang tidak digunakan dihapus (hanya bahasa sistem + en-US yang dipertahankan)
- Crash handler diganti stub (~7.8 MB)
- Wrapper dibuat di `~/.local/bin/`

### Deteksi Bahasa Sistem
Installer secara otomatis mendeteksi bahasa sistem dari variabel `$LANG`. Hanya file locale untuk bahasa sistem dan `en-US` (fallback) yang dipertahankan. Semua bahasa lain akan dihapus untuk menghemat ruang disk.

Contoh:
- Sistem berbahasa Indonesia (`id_ID.UTF-8`) → dipertahankan `id.pak` + `en-US.pak`
- Sistem berbahasa Jepang (`ja_JP.UTF-8`) → dipertahankan `ja.pak` + `en-US.pak`
- Sistem berbahasa Inggris (`en_US.UTF-8`) → dipertahankan `en-US.pak`

### 3. Jalankan Discord Phoenix

Setelah instalasi, wrapper akan tersedia di `~/.local/bin/`:

```bash
discord-canary   # jika kamu pakai Discord Canary
discord-ptb      # jika kamu pakai Discord PTB
discord          # jika kamu pakai Discord Stable
```

Setiap wrapper otomatis mencari direktori `phoenix-[0-9]*` terbaru dan menyetel `LD_PRELOAD` ke `inject.so`, sehingga telemetry diblokir saat Discord berjalan. Wrapper kompatibel setelah Discord update (deteksi versi secara dinamis).

Atau jalankan langsung via terminal:
```bash
LD_PRELOAD="$HOME/.config/discordcanary/inject.so" \
  /home/modz/.config/discordcanary/phoenix-2.0.101406/bin/discord-phoenix
```

### 4. Kembalikan ke asli (jika error)
```bash
./scripts/revert.sh
```

## Peringatan

- Setiap kali Discord update, binary akan ditimpa dan modifikasi hilang. Harus diulang setelah update.
- Modifikasi binary melanggar Discord Terms of Service. Gunakan dengan risiko sendiri.
- Jika Discord gagal mulai setelah modifikasi, jalankan `./scripts/revert.sh` untuk mengembalikan backup.
- Project ini menggunakan **akun dump** direkomendasikan untuk menghindari risiko akun utama.

## Lisensi

MIT License