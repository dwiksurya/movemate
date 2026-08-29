# PRD — MoveMate: Personal Workout Planner & Guided Workout App

## 1. Overview

**MoveMate** adalah aplikasi mobile untuk membantu user membuat, mengatur, dan menjalankan jadwal workout secara mandiri.

User dapat membuat workout berdasarkan hari, memilih gerakan dari exercise library, menentukan jumlah set, repetisi, durasi, dan waktu istirahat. Saat workout berlangsung, aplikasi akan memandu user dari satu exercise ke exercise berikutnya menggunakan timer otomatis.

Aplikasi juga menyediakan **default workout schedule** yang dapat langsung digunakan oleh user baru. Default program menggunakan pola **Full Body — 3 Days/Week**, yaitu workout pada hari Senin, Rabu, dan Jumat.

Data exercise seperti gambar, video/GIF, muscle target, equipment, instruksi, dan tips akan berasal dari ExerciseDB.

---

## 2. Goals

### Primary Goals

1. Memudahkan user membuat workout routine sendiri.
2. Menyediakan default workout routine yang siap digunakan.
3. Membantu user menjalankan workout tanpa harus melihat jam/timer terpisah.
4. Memberikan visual dan tutorial setiap gerakan.
5. Mengotomatisasi perpindahan exercise, rest, set berikutnya, dan exercise berikutnya.
6. Mencatat riwayat workout user.

### Non-Goals

Untuk MVP aplikasi tidak berfokus pada:

- Social media/community
- Nutrition tracking
- Calorie tracking yang kompleks
- AI personal trainer
- Integrasi smartwatch
- Program workout berbayar

---

## 3. Target User

### Beginner

User yang baru mulai workout dan membutuhkan panduan gerakan serta timer.

### Intermediate

User yang sudah memiliki routine sendiri dan ingin menjalankan workout dengan lebih praktis.

### Self-Programmed User

User yang sudah memiliki program workout sendiri dan ingin memasukkannya ke aplikasi.

---

## 4. Core User Flow

```text
Open App
   ↓
Home
   ↓
Today's Workout
   ↓
Start Workout
   ↓
Exercise
   ↓
Rest
   ↓
Next Set
   ↓
Rest
   ↓
Next Exercise
   ↓
...
   ↓
Workout Complete
   ↓
Workout Summary
```

Untuk user baru:

```text
First Launch
   ↓
Default Workout Schedule Created
   ↓
Home
   ↓
Today's Workout
   ↓
Start Workout
```

---

## 5. Main Navigation

Aplikasi memiliki 4 area utama:

```text
Home
Workouts
Exercises
Profile
```

### Home

- Workout hari ini
- Progress mingguan
- Last workout
- Quick Start
- Upcoming workout

### Workouts

- Workout routines
- Weekly schedule
- Default program
- Create workout
- Edit workout
- Workout history

### Exercises

Menampilkan exercise library.

### Profile

- User profile
- Workout statistics
- Preferences
- Timer settings

---

## 6. Home

### Today's Workout

Jika terdapat workout:

```text
Today's Workout

Full Body
5 Exercises
30 min

[ Start Workout ]
```

Jika tidak ada workout:

```text
REST DAY

No workout scheduled today.

Next workout:
Full Body — Wednesday
```

### Weekly Progress

```text
THIS WEEK

Mon  ✓
Tue  —
Wed  ✓
Thu  —
Fri  ✓
Sat  —
Sun  —

3 / 3 workouts
```

### Recent Workout

```text
Full Body
Yesterday

32 min
5 exercises
14 sets
```

---

## 7. Default Workout Schedule

Aplikasi menyediakan **default workout schedule** yang otomatis dibuat untuk user baru.

Program:

```text
Full Body — 3 Days/Week
```

Workout dilakukan setiap:

```text
Monday
Wednesday
Friday
```

Default schedule dapat:

- Diedit
- Diduplikasi
- Dihapus
- Dipindahkan ke hari lain
- Ditambahkan exercise
- Dihapus exercise
- Diubah jumlah set/repetisi
- Diubah durasi
- Diubah waktu istirahat

---

## 8. Default Monday Workout

### Monday — Full Body A

1. **Squat**
   - 3 sets × 10 reps

2. **Dumbbell Shoulder Press**
   - 3 sets × 10 reps

3. **Dumbbell Row**
   - 3 sets × 10 reps

4. **Biceps Curl**
   - 3 sets × 12 reps

5. **Plank**
   - 2 sets × 30 seconds
   - Time-based exercise
   - User dapat mengubah durasi menjadi 20–30 detik atau custom duration lainnya.

---

## 9. Default Wednesday Workout

### Wednesday — Full Body B

1. **Lunges**
   - 3 sets × 10 reps / leg
   - Mode: per-side

2. **Dumbbell Chest Press**
   - 3 sets × 10 reps

3. **Lateral Raise**
   - 3 sets × 12 reps

4. **Triceps Extension**
   - 3 sets × 12 reps

5. **Sit-up**
   - 3 sets × 12 reps

---

## 10. Default Friday Workout

### Friday — Full Body C

1. **Dumbbell Deadlift**
   - 3 sets × 10 reps

2. **Dumbbell Row**
   - 3 sets × 10 reps

3. **Shoulder Press**
   - 3 sets × 10 reps

4. **Hammer Curl**
   - 3 sets × 12 reps

5. **Leg Raise**
   - 3 sets × 10 reps

---

## 11. Default Schedule Overview

```text
FULL BODY — 3 DAYS/WEEK

MONDAY
────────────────────
Squat
3 × 10

Dumbbell Shoulder Press
3 × 10

Dumbbell Row
3 × 10

Biceps Curl
3 × 12

Plank
2 × 30 sec


WEDNESDAY
────────────────────
Lunges
3 × 10 / leg

Dumbbell Chest Press
3 × 10

Lateral Raise
3 × 12

Triceps Extension
3 × 12

Sit-up
3 × 12


FRIDAY
────────────────────
Dumbbell Deadlift
3 × 10

Dumbbell Row
3 × 10

Shoulder Press
3 × 10

Hammer Curl
3 × 12

Leg Raise
3 × 10
```

---

## 12. Default Rest Configuration

Recommended default:

| Exercise Type | Default Rest |
|---|---:|
| Compound exercise | 60 sec |
| Isolation exercise | 45 sec |
| Core exercise | 30 sec |
| Plank | 30 sec |

User dapat mengubah rest time untuk setiap exercise.

---

## 13. Workout Management

User dapat membuat workout sendiri.

### Create Workout

Input:

- Workout name
- Description
- Scheduled day
- Exercises
- Notes

Contoh:

```text
Workout Name
Upper Body A

Schedule
Monday

Exercises

1. Push Up
2. Dumbbell Bench Press
3. Shoulder Press
4. Plank

[ Add Exercise ]

[ Save Workout ]
```

---

## 14. Workout Structure

Setiap workout terdiri dari beberapa exercise.

```text
Upper Body A

1. Push Up
   3 sets × 12 reps
   Rest: 60 sec

2. Dumbbell Bench Press
   3 sets × 10 reps
   Rest: 90 sec

3. Shoulder Press
   3 sets × 10 reps
   Rest: 60 sec

4. Plank
   3 sets × 45 sec
   Rest: 30 sec
```

---

## 15. Exercise Configuration

### Rep-based

Untuk exercise seperti:

- Push Up
- Squat
- Bench Press
- Pull Up

Configuration:

```text
Sets
3

Reps
12

Rest
60 sec
```

### Time-based

Untuk exercise seperti:

- Plank
- Wall Sit
- Dead Hang

Configuration:

```text
Sets
3

Duration
45 sec

Rest
30 sec
```

### Per-Side Exercise

Untuk exercise seperti:

- Lunges
- Single-arm exercises
- Single-leg exercises

Configuration:

```text
Sets
3

Reps
10

Mode
Per Side
```

Workout player:

```text
LEFT
10 reps

RIGHT
10 reps
```

Satu set dianggap selesai setelah kedua sisi selesai.

---

## 16. Exercise Library

Exercise library menggunakan data ExerciseDB.

Data yang digunakan dapat mencakup:

- Exercise name
- Body part
- Target muscle
- Secondary muscles
- Equipment
- Image
- Video/GIF
- Instructions
- Exercise tips
- Variations

ExerciseDB digunakan sebagai sumber katalog exercise, visual, dan tutorial.

---

## 17. Exercise Detail

Contoh:

```text
[ Exercise Animation / Image ]

Push Up

Chest

Target Muscle
Pectoralis Major

Equipment
Bodyweight

Instructions

1. Start in a high plank position.
2. Lower your body toward the floor.
3. Push your body back up.

Tips

Keep your body straight.
Control the movement.

[ Add to Workout ]
```

---

## 18. Workout Player

Workout Player merupakan fitur utama aplikasi.

Ketika user menekan:

```text
[ Start Workout ]
```

aplikasi masuk ke Workout Player.

Contoh:

```text
SET 1 OF 3

[ Exercise Animation ]

PLANK

00:30

████████████████░░░░

Keep your core tight.

[ Pause ]
```

Timer otomatis menghitung mundur.

---

## 19. Time-Based Exercise

Contoh Plank:

```text
PLANK

Set 1 / 2

00:30
```

Countdown:

```text
00:30
00:29
00:28
...
00:03
00:02
00:01
00:00
```

Ketika mencapai `00:00`:

1. Timer berhenti.
2. Bunyi/notifikasi selesai.
3. Masuk ke Rest Timer.

---

## 20. Rep-Based Exercise

Untuk exercise berbasis repetisi:

```text
PUSH UP

Set 1 / 3

12 REPS

[ Complete Set ]
```

User melakukan 12 repetisi kemudian menekan:

```text
[ Complete Set ]
```

Aplikasi kemudian masuk ke Rest Timer.

---

## 21. Per-Side Exercise

Untuk exercise seperti Lunges:

```text
LUNGES

SET 1 / 3

LEFT

10 REPS
```

Setelah selesai:

```text
RIGHT

10 REPS
```

Set dianggap selesai setelah kedua sisi selesai.

Kemudian:

```text
REST

00:30
```

---

## 22. Rest Timer

Setelah exercise/set selesai:

```text
REST

00:30

████████████████░░░░

Next

Squat
Set 2

[ Skip Rest ]
```

Timer berjalan otomatis.

Ketika timer selesai:

```text
GET READY

3
2
1
```

Kemudian aplikasi otomatis masuk ke exercise/set berikutnya.

---

## 23. Pre-Exercise Countdown

Sebelum exercise dimulai:

```text
GET READY

3
2
1

PLANK
```

Default:

```text
5 seconds
```

User dapat mengubah atau menonaktifkan countdown.

---

## 24. Workout Controls

Workout Player menyediakan:

- Pause
- Resume
- Skip
- Previous
- Restart Set
- Finish Workout

Saat Pause:

```text
WORKOUT PAUSED

[ Resume ]

[ Restart Set ]

[ Finish Workout ]
```

---

## 25. Background Timer

Timer tetap berjalan ketika user:

- Mematikan layar
- Membuka notification panel
- Berpindah aplikasi sementara
- Mengunci device

Jika memungkinkan, aplikasi memberikan notification:

```text
Workout in progress

Plank
00:18 remaining
```

---

## 26. Audio & Haptic Feedback

User dapat mengaktifkan:

```text
Sound       ON
Vibration   ON
Countdown   ON
```

Feedback diberikan ketika:

- Countdown selesai
- Exercise selesai
- Rest selesai
- Exercise berikutnya dimulai
- Workout selesai

---

## 27. Workout Completion

Ketika semua exercise selesai:

```text
WORKOUT COMPLETE 🎉

Full Body A

Duration
34 min

Exercises
5

Sets
14

Completed
100%

[ Done ]
```

---

## 28. Workout Summary

Setelah workout selesai:

```text
Full Body A

34 min

Exercises
5

Sets
14
```

Jika menggunakan weight:

```text
Dumbbell Row
10 kg × 10
10 kg × 10
12 kg × 10
```

User dapat memberikan rating:

```text
How was your workout?

😫  😕  😐  🙂  🔥
```

Optional:

```text
Notes

Felt strong today.
```

---

## 29. Workout History

User dapat melihat semua workout yang pernah dilakukan.

```text
Workout History

Aug 19
Full Body A
34 min

Aug 17
Full Body B
41 min

Aug 15
Full Body C
38 min
```

Detail history:

```text
Full Body A
Aug 19, 2026

Squat
10 × 3

Dumbbell Shoulder Press
10 × 3

Dumbbell Row
10 × 3

Biceps Curl
12 × 3

Plank
30 sec × 2
```

---

## 30. Weekly Schedule

User dapat melihat jadwal dalam format kalender:

```text
MON   TUE   WED   THU   FRI   SAT   SUN
 A     —     B     —     C     —     —
```

Default:

```text
Monday
Full Body A

Wednesday
Full Body B

Friday
Full Body C
```

User dapat:

- Add workout
- Move workout
- Change schedule
- Duplicate workout
- Delete workout

---

## 31. Workout Templates

User dapat membuat template.

Default templates:

```text
Full Body A
Full Body B
Full Body C
```

User juga dapat membuat:

```text
Upper Body
Leg Day
Core
Home Workout
Morning Routine
```

Template dapat digunakan berulang kali.

---

## 32. Duplicate Workout

User dapat melakukan duplicate terhadap workout:

```text
Full Body A

[ Edit ]
[ Duplicate ]
```

Hasil:

```text
Full Body A Copy
```

User dapat mengubahnya menjadi:

```text
Full Body B
```

---

## 33. Rest Day

Jika tidak ada workout:

```text
REST DAY

Recovery is part of the workout.

Next workout:

Full Body B

Wednesday
```

---

## 34. Timer Modes

### Exercise Timer

Untuk:

- Plank
- Wall Sit
- Dead Hang
- Isometric exercises

### Rest Timer

Timer setelah set.

### Preparation Timer

Countdown sebelum exercise.

### Custom Stopwatch

```text
00:00:00

[ Start ]

[ Lap ]

[ Reset ]
```

---

## 35. Custom Timer

User dapat membuat timer sendiri:

```text
Custom Timer

Duration
01:30

[ Start ]
```

Useful untuk:

- Stretching
- Warm-up
- Cardio
- Mobility
- HIIT

---

## 36. Notifications

Aplikasi dapat mengingatkan user tentang workout yang dijadwalkan.

Contoh:

```text
Workout Reminder

Full Body A
Starts in 30 minutes.
```

User dapat mengatur:

```text
Workout Reminder
30 minutes before
```

---

## 37. Progress Tracking

Dashboard progress:

```text
WORKOUTS

This Week
3

This Month
12

Total
84
```

Progress dapat ditampilkan berdasarkan:

- Workout frequency
- Total workout duration
- Total sets
- Total reps
- Weight lifted
- Exercise PR

---

## 38. Personal Records

Untuk exercise berbasis weight/reps:

```text
PERSONAL RECORD

Dumbbell Row

Previous
10 kg × 10

New PR
12 kg × 10 🔥
```

---

## 39. Exercise Favorites

User dapat menyimpan exercise favorit:

```text
Favorites

❤️ Squat
❤️ Plank
❤️ Dumbbell Row
❤️ Shoulder Press
```

Favorites dapat digunakan saat membuat workout.

---

## 40. Search & Filter

### Search

```text
"shoulder"
```

### Body Part

- Chest
- Back
- Shoulders
- Arms
- Legs
- Waist

### Equipment

- Bodyweight
- Barbell
- Dumbbell
- Cable
- Machine
- Band

### Target Muscle

- Chest
- Biceps
- Triceps
- Quadriceps
- Hamstring
- Glutes
- Abs

---

## 41. Data Model — Conceptual

### User

```text
id
name
profile
preferences
```

### Workout

```text
id
name
description
schedule
is_default
created_at
updated_at
```

`is_default` digunakan untuk membedakan workout bawaan aplikasi dengan workout buatan user.

### Workout Exercise

```text
id
workout_id
exercise_id
order
sets
mode
rest_duration
```

Mode:

```text
reps
duration
per_side
```

### Exercise Set

```text
set_number
reps
duration
weight
rest_duration
completed
```

### Workout Session

```text
id
workout_id
started_at
completed_at
duration
status
```

### Workout Set Result

```text
exercise_id
set_number
side
reps
duration
weight
completed
```

---

## 42. Default Seed Data

### Workout: Full Body A

```text
Day: Monday

1. Squat
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

2. Dumbbell Shoulder Press
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

3. Dumbbell Row
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

4. Biceps Curl
   mode: reps
   sets: 3
   reps: 12
   rest: 45 sec

5. Plank
   mode: duration
   sets: 2
   duration: 30 sec
   rest: 30 sec
```

### Workout: Full Body B

```text
Day: Wednesday

1. Lunges
   mode: per_side
   sets: 3
   reps: 10
   rest: 60 sec

2. Dumbbell Chest Press
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

3. Lateral Raise
   mode: reps
   sets: 3
   reps: 12
   rest: 45 sec

4. Triceps Extension
   mode: reps
   sets: 3
   reps: 12
   rest: 45 sec

5. Sit-up
   mode: reps
   sets: 3
   reps: 12
   rest: 30 sec
```

### Workout: Full Body C

```text
Day: Friday

1. Dumbbell Deadlift
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

2. Dumbbell Row
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

3. Shoulder Press
   mode: reps
   sets: 3
   reps: 10
   rest: 60 sec

4. Hammer Curl
   mode: reps
   sets: 3
   reps: 12
   rest: 45 sec

5. Leg Raise
   mode: reps
   sets: 3
   reps: 10
   rest: 30 sec
```

---

## 43. Default Data Initialization

Pada first launch:

```text
Check User
   ↓
Is Default Schedule Created?
   ├── YES → Open Home
   │
   └── NO
        ↓
Create Full Body A
Create Full Body B
Create Full Body C
        ↓
Assign:
Monday → Full Body A
Wednesday → Full Body B
Friday → Full Body C
        ↓
Open Home
```

Default workout **tidak boleh dibuat ulang** setiap kali aplikasi dibuka.

Jika user menghapus default workout, aplikasi tidak otomatis membuatnya kembali.

---

## 44. Important Exercise Data Strategy

ExerciseDB digunakan sebagai **exercise catalog**, sedangkan konfigurasi workout milik user disimpan secara terpisah.

Contoh:

```text
ExerciseDB

Plank
exerciseId: xxx
target: Abs
image: ...
instructions: ...
```

User Workout:

```text
Plank
2 sets
30 sec
30 sec rest
```

Dengan demikian exercise yang sama dapat digunakan di banyak workout dengan konfigurasi berbeda.

---

## 45. Exercise Matching

Default seed harus melakukan mapping exercise ke exercise ID dari ExerciseDB.

Exercise yang dibutuhkan:

```text
Squat
Dumbbell Shoulder Press
Dumbbell Row
Biceps Curl
Plank
Lunges
Dumbbell Chest Press
Lateral Raise
Triceps Extension
Sit-up
Dumbbell Deadlift
Shoulder Press
Hammer Curl
Leg Raise
```

Jika terdapat lebih dari satu variasi exercise dengan nama serupa, seed harus memilih exercise yang paling sesuai dengan equipment dan target muscle yang diharapkan.

Contoh:

```text
Dumbbell Row
→ Equipment: Dumbbell

Dumbbell Shoulder Press
→ Equipment: Dumbbell

Dumbbell Deadlift
→ Equipment: Dumbbell
```

---

## 46. Offline Considerations

Exercise yang sudah digunakan dalam workout sebaiknya tetap dapat ditampilkan ketika koneksi internet tidak tersedia.

Minimal data yang perlu tersedia secara lokal:

- Exercise name
- Exercise ID
- Image
- Basic instructions
- Workout configuration
- Timer configuration

Workout timer tidak boleh bergantung pada koneksi internet setelah workout dimulai.

---

## 47. Error & Edge Cases

### User keluar dari aplikasi saat workout

Workout tetap dapat dilanjutkan.

### User mengunci layar

Timer tetap berjalan.

### User kehilangan internet

Workout yang sudah tersimpan tetap dapat dijalankan.

### User menekan Finish

Tampilkan confirmation:

```text
Finish workout?

Your progress will be saved.

[ Cancel ]
[ Finish ]
```

### Exercise tidak tersedia

Jika exercise dari default schedule tidak dapat ditemukan pada exercise catalog:

```text
Exercise unavailable

Dumbbell Deadlift could not be loaded.

[ Replace Exercise ]
```

---

## 48. MVP Scope

### Must Have

- User profile
- Default workout schedule
- Home
- Weekly schedule
- Workout creation
- Workout scheduling
- Exercise library
- Exercise search
- Exercise detail
- Exercise image/tutorial
- Add exercise to workout
- Set/reps configuration
- Duration configuration
- Per-side exercise configuration
- Rest timer
- Exercise timer
- Preparation countdown
- Workout player
- Pause/resume
- Skip
- Workout completion
- Workout history
- Basic notifications
- Sound/haptic feedback
- Favorite exercises

### Nice to Have

- Personal records
- Weight tracking
- Custom timer
- Workout templates
- Progress statistics
- Offline exercise data
- Dark mode

### Future

- AI workout generator
- AI form analysis
- Health platform integration
- Smartwatch integration
- Heart-rate tracking
- Calorie estimation
- Social/community
- Workout sharing
- Cloud synchronization
- Coach/trainer accounts

---

## 49. Success Metrics

MVP dianggap berhasil apabila:

1. User dapat langsung menjalankan workout tanpa konfigurasi tambahan.
2. User dapat membuat workout dalam waktu kurang dari 2 menit.
3. User dapat menjalankan workout tanpa membutuhkan timer eksternal.
4. Timer exercise dan rest berjalan secara otomatis.
5. User dapat menyelesaikan workout dari awal sampai akhir tanpa kembali ke halaman utama.
6. User dapat melihat kembali workout yang telah selesai.
7. User dapat menemukan exercise dengan search/filter.
8. User dapat memahami cara melakukan exercise melalui visual dan tutorial.
9. Default schedule berhasil membuat user dapat memulai workout pada Senin, Rabu, atau Jumat.
10. User dapat mengubah default schedule sesuai kebutuhannya.

---

## 50. Product Principle

Aplikasi harus terasa seperti **personal workout companion**, bukan sekadar workout tracker.

Prinsip utama:

> **Plan it → Start it → Follow the timer → Finish it → Track your progress**

User dapat membuat rencana sendiri atau menggunakan default program. Setelah workout dimulai, aplikasi mengambil alih pekerjaan selama sesi berlangsung: menampilkan gerakan, menghitung waktu, memberikan waktu istirahat, menangani set berikutnya, dan memindahkan user ke exercise berikutnya secara otomatis.
