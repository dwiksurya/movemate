# MoveMate — Implementation Plan

> Rencana teknis untuk membangun produk yang dideskripsikan pada [PRD.md](PRD.md).
> Dokumen ini berisi keputusan teknis, arsitektur, data, dan urutan pengerjaan (milestone) beserta kriteria selesai (DoD) per milestone.

---

## 1. Ringkasan

MoveMate adalah aplikasi mobile **lokal-first** untuk merencanakan dan menjalankan workout dengan panduan timer otomatis. Nilai inti aplikasi ada di **Workout Player** (PRD §18–26): setelah workout dimulai, aplikasi mengambil alih — countdown, timer exercise, rest timer, perpindahan set/exercise — tanpa bergantung pada koneksi internet.

Karena itu strategi pengerjaan memakai pola **tracer bullet**: vertical slice end-to-end (seed default program → Home → Player → Workout Complete) dibangun dan dibuktikan jalan sejak milestone pertama, lalu fitur sisanya dibangun mengelilingi slice tersebut.

Urutan milestone:

| # | Milestone | Fokus |
|---|---|---|
| M0 | Fondasi & Tracer Bullet | Setup, DB, seed default, Home minimal, Player minimal |
| M1 | ExerciseDB & Exercise Library | Katalog, cache offline, search/filter, detail, favorit |
| M2 | Workout Management | CRUD workout, konfigurasi exercise, weekly schedule |
| M3 | Workout Player Lengkap | Per-side, kontrol penuh, audio/haptic, background timer |
| M4 | History & Progress | Session recording, history, weekly progress, stats |
| M5 | Notifications, Profile & Polish | Reminder, preferensi, edge cases, dark mode, QA |

---

## 2. Keputusan Teknis

### 2.1 Tech Stack

**Rekomendasi: Flutter (Dart).**

Alasan terhadap kebutuhan PRD:

- **Timer & animasi** menjadi jantung aplikasi — Flutter punya kontrol penuh atas render loop dan tidak bergantung pada webview/bridge untuk animasi (GIF exercise berjalan mulus).
- **Satu codebase** untuk Android + iOS dengan ekosistem package yang menutupi semua kebutuhan MVP (lihat 2.4).
- **Background-safe timer** bisa dicapai dengan desain timestamp-based (§3.3) yang tidak bergantung pada mekanisme platform.

Alternatif yang dipertimbangkan:

| Opsi | Catatan |
|---|---|
| React Native (Expo) | Layak jika tim sudah solid JavaScript. Risiko: performa GIF + juggling native modules untuk background timer & notifikasi. |
| Native (Kotlin + Swift) | Terbaik per platform, tapi 2× effort untuk MVP — tidak sepadan untuk cakupan fitur ini. |

Keputusan final tetap fleksibel — struktur plan ini tidak terikat framework, tetapi contoh teknis di bawah memakai istilah Flutter.

### 2.2 Prinsip Arsitektur: Local-First

Semua data milik user (workout, konfigurasi, riwayat, preferensi) **hanya tersimpan lokal** (SQLite). Internet hanya dibutuhkan untuk katalog ExerciseDB, dan data katalog yang pernah diambil di-cache permanen (PRD §46). Setelah workout dimulai, **tidak ada kode path yang memerlukan jaringan**.

### 2.3 State Management & Layering

- **State:** Riverpod (atau setara: Bloc). Player memakai `StateNotifier`/`Bloc` yang membungkus **state machine pure-Dart** (§3.2) — logika timer sepenuhnya terpisah dari UI sehingga unit-testable.
- **Layering:**

```text
presentation/   screens, widgets, controllers (Riverpod)
domain/         entities, player state machine, queue builder, scheduler (pure, tanpa Flutter)
data/           Drift DB, repositories, ExerciseDB API client, seed loader
```

Aturan dependensi: `presentation → domain → data` tidak melompat; domain tidak mengimpor Flutter/IO.

### 2.4 Package Kunci (Flutter)

| Kebutuhan | Package |
|---|---|
| Database lokal | `drift` (SQLite, type-safe, mendukung streaming reaktif) |
| HTTP | `dio` + retry interceptor |
| Gambar/GIF cache | `cached_network_image` (disk cache) |
| Notifikasi lokal | `flutter_local_notifications` + `timezone` |
| Wakelock | `wakelock_plus` (layar tetap nyala saat player aktif) |
| Audio feedback | `audioplayers` (sound pool pendek: beep 3-2-1, start, rest-end, complete) |
| Haptic | `HapticFeedback` (built-in) |
| Router | `go_router` |

---

## 3. Arsitektur Inti

### 3.1 Struktur Proyek

```text
lib/
  app/                bootstrap, router, theme
  features/
    home/             today's workout, weekly progress, recent
    workouts/         routines list, create/edit, weekly schedule, history
    exercises/        library, search/filter, detail, favorites
    player/           workout player screens + player controller
    history/          history list + detail, stats
    profile/          profile, preferences, timer settings
  domain/
    player/           state machine, queue builder, timer engine
    model/            Workout, WorkoutExercise, SetResult, Session
  data/
    db/               Drift schema + DAOs
    exercisedb/       API client, DTO, mapper
    seed/             default program loader + exercise matching
  shared/             widgets, utils, formatters
assets/
  seed/default_program.json
  sounds/             tick.mp3, beep.mp3, rest_end.mp3, complete.mp3
```

### 3.2 Player State Machine (domain, pure Dart)

Seluruh workout di-*flatten* menjadi **antrean step** oleh `QueueBuilder`:

```text
Workout (5 exercises, mis. Full Body A)
  → PrepStep(Squat) → WorkStep(Squat, set 1, reps 10) → RestStep(60s)
  → WorkStep(Squat, set 2, reps 10) → RestStep(60s)
  → WorkStep(Squat, set 3, reps 10) → RestStep(60s)
  → PrepStep(Dumbbell Shoulder Press) → WorkStep(...) ...
  → (exercise terakhir, set terakhir) → CompletedStep
```

Aturan antrean:

- **Rest** mengikuti setiap set; rest **dilewati** setelah set terakhir dari exercise terakhir (langsung `CompletedStep`).
- **Per-side** (PRD §21): satu set per-side = `WorkStep(side: left)` → `WorkStep(side: right)` → `RestStep`. Kedua sisi selesai = 1 set selesai.
- **Prep countdown** (default 5 detik, bisa dimatikan — PRD §23) muncul sebelum work step pertama dari tiap exercise; opsional sebelum tiap set (setting).

State machine (enum + payload):

```text
states:      idle → prep → working → resting → finished
             paused menempel pada state apa pun (menyimpan sisa waktu)
transisi:    tick, completeSet (rep-based), auto-advance (duration/rest habis),
             skip, previous, restartSet, pause, resume, finishWorkout
```

Setiap transisi menghasilkan event (untuk audio/haptic via pengaturan — PRD §26) dan **menyimpan snapshot** (`stepIndex`, sisa waktu) ke DB — dasar mekanisme resume jika aplikasi dibunuh (PRD §47).

### 3.3 Timer Engine: Timestamp-Based

Timer **tidak** dihitung dengan decrement per tick (rentan drift saat app di-background/lag). Sebagai gantinya:

- Setiap state menyimpan `endsAt` (instant monotonik) + `accumulatedPaused`.
- UI membaca `remaining = endsAt - now` setiap tick render; logika maju state dievaluasi dari nilai itu.
- Saat resume dari background, waktu yang seharusnya berlalu otomatis benar.
- `wakelock_plus` aktif selama player di depan agar layar tidak mati di tengah set; bila layar tetap mati, timer tetap akurat saat dibuka kembali, dan notifikasi progress (opsional) menampilkan sisa waktu (PRD §25).

### 3.4 Resume & Edge Cases (PRD §47)

| Kasus | Perlakuan |
|---|---|
| App dibunuh saat workout | Snapshot step index + sisa waktu di DB → Home menawarkan "Lanjutkan workout" |
| Layar dikunci / pindah app sementara | Timestamp-based timer tetap benar; wakelock mencegah layar mati saat aktif digunakan |
| Offline total | Player 100% dari cache lokal |
| Finish dini | Dialog konfirmasi → session disimpan partial dengan set yang sudah selesai |
| Exercise katalog tidak ditemukan | Exercise ditandai `unresolved`; player menawarkan Replace Exercise |

---

## 4. Data & Storage

### 4.1 Skema (Drift / SQLite)

Sesuai model konseptual PRD §41, dikonkretkan:

```text
exercises_cache     id TEXT PK (ExerciseDB id), name, body_part, target,
                    equipment, gif_url, instructions TEXT,
                    secondary_muscles TEXT(json), tips TEXT,
                    fetched_at
workouts            id PK, name, description, notes, is_default BOOL,
                    is_template BOOL, created_at, updated_at
schedule_slots      id PK, workout_id FK, weekday INT (1=Mon..7=Sun)
                    -- tabel terpisah agar 1 workout bisa dipindah/ditambah hari
workout_exercises   id PK, workout_id FK, exercise_db_id FK→exercises_cache,
                    sort_order INT, sets INT, mode TEXT(reps|duration|per_side),
                    reps INT?, duration_sec INT?, rest_sec INT,
                    unresolved BOOL DEFAULT 0
sessions            id PK, workout_id FK, started_at, completed_at?,
                    duration_sec?, status TEXT(active|completed|finished_early),
                    rating INT?, notes TEXT?
set_results         id PK, session_id FK, workout_exercise_id FK,
                    set_number INT, side TEXT(none|left|right),
                    reps INT?, duration_sec INT?, weight REAL?,
                    completed BOOL
favorites           exercise_db_id PK
app_settings        key PK, value    -- sound, vibration, countdown, prep_sec,
                                     -- reminder_offset_min, dark_mode
app_meta            key PK, value    -- default_seeded, catalog_synced_at, dsb.
```

Catatan desain:

- `workout_exercises.exercise_db_id` menyimpan **ID katalog**, bukan salinan data — exercise yang sama bisa dipakai banyak workout dengan konfigurasi berbeda (PRD §44).
- Snapshots resume player disimpan pada `sessions` (kolom `current_step_index`, `current_step_remaining_sec`) atau tabel kecil `session_state` — cukup satu cara, dipilih saat implementasi M0.
- Weekly progress dihitung dari `sessions.status = completed|finished_early` per tanggal lokal.

### 4.2 Seed Default Program (PRD §42–§43, §45)

- Mapping 14 exercise ke ExerciseDB ID **diverifikasi manual sekali** dan dikunci dalam `assets/seed/default_program.json` (nama, exerciseDbId, equipment, target, konfigurasi set/mode/rest). Ini menghindari salah match saat runtime.
- First launch: jika `app_meta.default_seeded` belum ada → insert 3 workout (`is_default=1`) + slot Senin/Rabu/Jumat → set flag. **Tidak pernah re-seed**; jika user menghapus default, tidak dibuat ulang.
- Jika ID di JSON tidak ada di cache (belum pernah sync katalog), workout tetap dibuat dengan `unresolved=1` dan aplikasi menawarkan Replace (PRD §47).

### 4.3 Integrasi ExerciseDB (PRD §16, §40, §44, §46)

- API client di balik interface `ExerciseCatalogRepository` sehingga provider (RapidAPI vs endpoint resmi ExerciseDB) dapat ditukar tanpa menyentuh UI.
- **Sinkronisasi**: catalog list di-fetch on-demand per halaman + refresh berkala (mis. 7 hari, `app_meta.catalog_synced_at`). Detail exercise di-fetch saat dibuka/dipilih.
- **Prefetch wajib**: saat exercise ditambahkan ke workout, detail + GIF diunduh ke cache di background — menjamin PRD §46 (exercise yang dipakai workout selalu tersedia offline).
- **Rate limit**: selalu render dari cache dulu, fetch batch dengan exponential backoff, jangan fetch ulang yang sudah ada di `exercises_cache`.
- **Search/filter** (nama, body part, equipment, target muscle) dijalankan **di atas SQLite cache** (bukan API) agar instan dan bekerja offline.

---

## 5. Milestone & Kriteria Selesai

> Estimasi untuk 1 developer full-time; tim 2 orang bisa memparalelkan M1↔M2 dan M4↔M5.

### M0 — Fondasi & Tracer Bullet (± 1,5 minggu)

Tugas:

1. Bootstrap proyek Flutter: struktur folder §3.1, theming dasar (light/dark token), `go_router` dengan 4 tab (Home, Workouts, Exercises, Profile).
2. Setup Drift + skema §4.1 + migration baseline.
3. Seed loader + `default_program.json` (3 workout, Mon/Wed/Fri) + flag `default_seeded`.
4. Home minimal: Today's Workout (ada/tidak) + tombol Start.
5. **Player minimal**: state machine + queue builder + timer engine; dukung mode `reps` (tombol Complete Set) dan `duration` (countdown) + Rest timer + Prep countdown; layar Workout Complete + simpan `sessions` + `set_results`.
6. Screens Exercises & Workouts sebagai placeholder stub.

DoD:

- ✅ Aplikasi baru di-install → default schedule ter-seed satu kali saja (re-launch tidak men-duplikasi).
- ✅ Dari Home: Start Workout → menjalankan Full Body A sampai layar Workout Complete → data session tersimpan.
- ✅ Timer akurat setelah app di-background 1 menit lalu dibuka lagi (timestamp-based terbukti).
- ✅ State machine punya unit test untuk semua transisi utama.

### M1 — ExerciseDB & Exercise Library (± 1,5 minggu)

Tugas:

1. API client + DTO + mapper ke `exercises_cache`; sinkronisasi on-demand + refresh berkala.
2. Exercise Library: list paginated (dari cache), search nama (debounced), filter body part / equipment / target muscle.
3. Exercise Detail (PRD §17): GIF/image, target muscle, equipment, instructions, tips, tombol Add to Workout.
4. Favorites (toggle + tab/list favorit).
5. Prefetch offline: add-to-workout & add-to-favorites memicu unduh detail + GIF.
6. `unresolved` exercise flow: badge + dialog Replace Exercise.

DoD:

- ✅ Search & filter instan dari cache dan tetap berfungsi mode pesawat.
- ✅ Exercise yang ada di workout default tampil lengkap (gambar + instruksi) tanpa jaringan.
- ✅ Rate limit aman: tidak ada request untuk data yang sudah ter-cache.

### M2 — Workout Management (± 1,5 minggu)

Tugas:

1. Workouts tab: daftar routines (default + buatan user), badge default.
2. Create/Edit workout (PRD §13–15): name, description, day assignment, add exercise dari library (dengan filter + favorit), konfigurasi sets / reps / duration / per-side / rest per exercise, reorder (drag), hapus exercise.
3. Duplicate workout (+`Copy` suffix, PRD §32), delete workout (dengan konfirmasi).
4. Weekly Schedule view (PRD §30): grid 7 hari, move workout ke hari lain, add workout ke hari, hapus dari hari.
5. Rest Day screen (PRD §33) dengan next workout.

DoD:

- ✅ User dapat membuat workout lengkap < 2 menit (metrik sukses PRD §49).
- ✅ Default schedule bisa diedit/diduplikasi/dihapus/dipindah hari (PRD §7).
- ✅ Perubahan schedule langsung terlihat di Home (Drift stream reaktif).

### M3 — Workout Player Lengkap (± 1 minggu)

Tugas:

1. Per-side flow lengkap (LEFT → RIGHT → rest) di player (PRD §21).
2. Kontrol lengkap (PRD §24): Pause/Resume, Skip, Previous, Restart Set, Finish (dengan dialog konfirmasi).
3. Audio & haptic feedback pada titik-titik PRD §26, dikendalikan settings.
4. Background: wakelock saat player aktif; notifikasi progress opsional (sisa waktu — PRD §25); resume setelah proses dibunuh (snapshot §3.2).
5. Timer settings di Profile: prep countdown on/off + durasi, sound/vibration toggle.
6. Custom duration per exercise (ubah durasi plank 20–30 detik/custom — PRD §8).

DoD:

- ✅ Workout penuh dapat diselesaikan **tanpa keluar dari player** dan tanpa timer eksternal (PRD §49 poin 3, 5).
- ✅ Lock screen / pindah app / kill app: timer tetap benar & workout bisa dilanjutkan.
- ✅ Feedback audio/haptic sesuai pengaturan (matikan sound → hanya haptic, dst.).

### M4 — History & Progress (± 1 minggu)

Tugas:

1. Home: Weekly Progress strip (PRD §6), Recent/Last workout card.
2. Workout History list (PRD §29) + detail per session (exercise, sets, reps/duration, weight jika ada).
3. Weight per set (opsional input saat set rep-based) + simpan di `set_results`.
4. Stats dasar (PRD §37): workouts this week/month/total; tampil di Profile.
5. Rating + notes sesi (PRD §28) di layar Workout Complete.

DoD:

- ✅ Riwayat tampil benar lintas hari/zona waktu (pakai tanggal lokal).
- ✅ Weekly progress di Home cocok dengan data session nyata.

### M5 — Notifications, Profile & Polish (± 1 minggu)

Tugas:

1. Workout reminder: jadwalkan notifikasi lokal dari `schedule_slots` − offset (PRD §36); reschedule otomatis saat schedule berubah; izin notifikasi dengan onboarding ringan.
2. Profile: nama, statistik ringkas, semua preferensi terpusat.
3. Edge cases audit terhadap PRD §47 (checklist manual per perangkat).
4. Dark mode (nice-to-have), empty states, loading skeletons, animasi transisi player.
5. QA lintas perangkat (Android fisik + iOS simulator/fisik), perf: cold start, memori saat GIF berjalan.

DoD:

- ✅ Reminder muncul sesuai offset yang diatur dan tidak muncul lagi setelah workout selesai/hari dihapus.
- ✅ Seluruh item **Must Have** PRD §48 tercentang.

---

## 6. Pemetaan Scope MVP (PRD §48) → Milestone

| Blok Must Have | Milestone |
|---|---|
| Default workout schedule + seed | M0 |
| Home + Start + Player dasar + completion | M0 |
| Exercise library, search, detail, favorit | M1 |
| Workout creation/edit/scheduling/weekly schedule | M2 |
| Per-side, kontrol penuh, background timer, audio/haptic, timer settings | M3 |
| History, weekly progress, stats dasar | M4 |
| Notifications | M5 |

Nice to Have (bisa masuk bila waktu tersisa): Personal Records (M4+), Custom/Stopwatch timer (M5), Workout Templates (M2), Dark mode (M5). Offline exercise data bukan nice-to-have di sini — sudah menjadi kebutuhan inti (M1, PRD §46).

---

## 7. Risiko & Mitigasi

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Rate limit / perubahan API ExerciseDB | Library & gambar gagal load | Cache agresif + interface `ExerciseCatalogRepository` untuk ganti provider; verifikasi lisensi bila ingin bundling snapshot katalog |
| GIF besar memakan storage/memori | App berat, storage penuh | Disk cache dengan batas ukuran + LRU eviction; unduh hanya exercise yang dipakai/difavoritkan |
| Background timer di iOS | Timer berhenti saat app suspend | Timestamp-based engine (tidak butuh CPU saat background); wakelock saat foreground; notifikasi progress sebagai kompensasi |
| Salah match exercise seed | Default program memuat gerakan salah | Mapping diverifikasi manual & dikunci di JSON fixture; `unresolved` + Replace sebagai jaring pengaman |
| Scope creep (fitur Future §48) | MVP molor | Semua fitur Future dilarang masuk branch MVP; nice-to-have hanya setelah DoD M0–M5 |

---

## 8. Strategi Testing

- **Unit (domain)**: state machine player (semua transisi & kasus pause/skip/restart), queue builder (reps/duration/per-side mix), seed init (idempoten), scheduler reminder.
- **Widget**: Home (workout vs rest day), player screen tiap tipe state, form create workout (validasi).
- **Integration**: happy path default program end-to-end dengan fake catalog repository.
- **Manual per perangkat**: lock screen saat timer, kill & resume, mode pesawat penuh, notifikasi & izin, audio via speaker/bluetooth.

---

## 9. Estimasi Total

**± 6,5–8 minggu** (1 dev full-time) sampai seluruh Must Have PRD §48 selesai dan lolos DoD M0–M5. Dengan 2 dev: **± 4–5 minggu** (M1 ∥ M2, M4 ∥ M5).

---

## 10. Langkah Berikutnya

1. Setujui pilihan stack (Flutter direkomendasikan; lihat §2.1).
2. Buat akun API key ExerciseDB dan verifikasi endpoint/response shape.
3. Mulai M0: bootstrap proyek + skema DB + fixture `default_program.json` (verifikasi manual 14 exercise).
4. Tambahkan repository Git + CI dasar (analyze + unit test) sebelum kode fitur pertama.
