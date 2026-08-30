# MoveMate

Personal workout planner & guided workout app — buat jadwal workout per hari, jalankan dengan timer otomatis (exercise → rest → set berikutnya), dan pantau riwayat & progresnya. Local-first: semua data tersimpan di SQLite di perangkat, tanpa akun & tanpa server.

## Fitur

- **Default program siap pakai** — Full Body A/B/C (Sen/Rab/Jum) ter-seed otomatis sekali saat pertama install, bebas diedit/diduplikasi/dihapus.
- **Workout management** — CRUD routine lengkap: nama, deskripsi, assignment hari, add exercise dari library, konfigurasi sets/reps/duration/per-side/rest per exercise, reorder, weekly schedule grid 7 hari, rest day screen.
- **Exercise library** — katalog ExerciseDB (GIF, target muscle, equipment, instruksi) dengan search debounced + filter body part / equipment / muscle, favorites, dan prefetch offline — semuanya berfungsi mode pesawat.
- **Workout player** — prep countdown, mode reps/duration/per-side (LEFT → RIGHT), rest timer, pause/skip/previous/restart/finish, audio + haptic feedback, wakelock, dan resume yang akurat walau app di-background atau di-kill (timer timestamp-based).
- **History & progress** — weekly progress strip, riwayat sesi lengkap (sets, reps/duration, weight per set), stats (mingguan/bulanan/total), rating + notes per sesi.
- **Reminders & profil** — notifikasi lokal workout reminder yang otomatis reschedule saat jadwal berubah, timer settings, preferensi sound/vibration, dark mode.

## Teknologi

- Flutter (stable channel) + Dart
- Riverpod (state management) + go_router (navigation)
- Drift (SQLite lokal, stream reaktif) — local-first, tanpa backend
- dio + cached_network_image (ExerciseDB API & GIF caching)
- audioplayers, wakelock_plus, flutter_local_notifications + timezone
- Arsitektur berlapis: `domain` (pure Dart, full testable) / `data` / `features`

## Menjalankan

```bash
flutter pub get

# Jalankan (API key ExerciseDB opsional — tanpa itu library tetap jalan dari cache)
flutter run --dart-define=EXERCISEDB_API_KEY=<key>
# atau simpan key di movemate.local.env (di-gitignore) lalu:
flutter run --dart-define-from-file=movemate.local.env
```

API key gratis dari [ExerciseDB di RapidAPI](https://rapidapi.com/justin-WFnsXh_tTr/api/exercisedb).

## Testing

```bash
flutter analyze   # bersih, no issues
flutter test      # 73 unit test (state machine, queue builder, seed, repositories, reminder scheduler, dates)
```

## Dokumentasi

| Dokumen | Isi |
|---|---|
| [docs/PRD.md](docs/PRD.md) | Product Requirements Document — scope, user flow, spesifikasi fitur, data model, seed default program |
| [docs/PLAN.md](docs/PLAN.md) | Implementation plan — keputusan teknis, arsitektur, skema DB, milestone M0–M5 dengan kriteria selesai |

## Status

✅ **MVP selesai (M0–M5 terimplementasi)** — seluruh blok *Must Have* PRD §48 tercentang. Lihat [docs/PLAN.md](docs/PLAN.md) §5 untuk kriteria selesai per milestone.

- Flutter (stable), Riverpod + go_router + Drift (SQLite lokal).
- Seed default program Full Body A/B/C (Mon/Rab/Jum) idempoten.
- Player lengkap: per-side flow, kontrol penuh, audio/haptic feedback, wakelock, resume setelah app di-kill — timer timestamp-based yang akurat lintas background.
- History, weight per set, stats, rating + notes, workout reminders, profil & dark mode.
- `flutter analyze` bersih, 73 unit test lulus (state machine, queue builder, seed, repositories, reminder scheduler, dates).
