# ClassFlow — Classroom Toolkit for Teachers (Android)

A clean white-and-blue Android application built with Flutter for classroom teachers, featuring a 100% English interface, wavy-bordered tool cards, and smooth animations.

## Download APK

- **Modern Android phones (64-bit ARM, recommended — 18 MB):**
  [`releases/ClassFlow-v1.0.0-arm64-v8a.apk`](https://github.com/onlyme26072006-hash/classflow-teacher-android/raw/main/releases/ClassFlow-v1.0.0-arm64-v8a.apk)
- **Older 32-bit Android devices (15.6 MB):**
  [`releases/ClassFlow-v1.0.0-armeabi-v7a.apk`](https://github.com/onlyme26072006-hash/classflow-teacher-android/raw/main/releases/ClassFlow-v1.0.0-armeabi-v7a.apk)

## Features

1. **Random Number Picker**
   - Pick random numbers within any `From` – `To` integer range (with quick presets).
   - **No-Repeat Mode** tracks drawn numbers, remaining pool count, and draw history.
   - **Team Draw (No-Repeat)** assigns unique non-repeating numbers into teams either step-by-step or via one-tap **Auto Split All**.

2. **Auto Team Generator**
   - Manage multiple saved class rosters locally on-device.
   - Add students individually, import `.txt` / `.csv` / `.tsv` files, or write/paste rosters using **`stt Student Name`** syntax (e.g. `1 Alice`, `2. Bob`, `3) Charlie`, `4 - Diana`).
   - Exclude absent students with checkboxes, generate balanced random teams by team count or students per team, optionally assign team leaders, and copy formatted teams or send the class directly to the wheel.

3. **Spinning Wheel**
   - Add custom items, bulk-paste entries, or import your active student roster.
   - Physics-eased spinning wheel with mathematically exact pointer landing detection.
   - **Auto-remove landed item** toggle plus manual **Remove Item** / **Keep Item** / **Undo & Keep** controls and a **Removed After Spin** restore tray.

## Build & Test

```bash
flutter analyze
flutter test
flutter build apk --release
```
