# MoveMate

Personal workout planner & guided workout app — buat jadwal workout per hari, jalankan dengan timer otomatis (exercise → rest → set berikutnya), dan pantau riwayatnya.

## Dokumentasi

| Dokumen | Isi |
|---|---|
| [docs/PRD.md](docs/PRD.md) | Product Requirements Document — scope, user flow, spesifikasi fitur, data model, seed default program |
| [docs/PLAN.md](docs/PLAN.md) | Implementation plan — keputusan teknis, arsitektur, skema DB, milestone M0–M5 dengan kriteria selesai |

## Status

🚧 **M0 (Fondasi & Tracer Bullet) terimplementasi** — lihat [docs/PLAN.md](docs/PLAN.md) §5.

- Flutter 3.47 stable, Riverpod + go_router + Drift (SQLite lokal).
- Seed default program Full Body A/B/C (Mon/Rab/Jum) idempoten.
- Workout Player minimal: prep countdown, mode reps/duration/per-side, rest timer, pause, skip, finish — timer timestamp-based yang akurat lintas background.
- `flutter analyze` bersih, 25 unit test lulus (state machine, queue builder, seed).
- Berikutnya: M1 — integrasi ExerciseDB + exercise library.
