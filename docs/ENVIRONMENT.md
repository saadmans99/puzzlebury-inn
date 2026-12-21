# Environment record (update as tools are installed)
Recorded: 2026-12-20
- OS: Windows 11 Pro
- node: v22.19.0
- npm: 10.9.3
- git: git version 2.56.0.windows.3
- java (system): java version "21.0.8" 2025-07-15 LTS
- winget: v1.30.320
- adb on PATH: none
- godot on PATH: none

## Project toolchain (all inside F:\PuzzleburyInn\toolchain, verified by SHA)
- Godot 4.8-stable (4.8.stable.official.6b1d9928d), self-contained mode (`._sc_`), data in toolchain/godot/editor_data
- Export templates 4.8.stable in toolchain/godot/editor_data/export_templates/4.8.stable
- JDK: Temurin 17.0.21.1+2 at toolchain/jdk17/jdk-17.0.21.1+2 (system Java 21 untouched)
- Android cmdline-tools 17093898 at toolchain/android-sdk/cmdline-tools/latest
- SDK packages per Godot 4.8 docs: platform-tools, build-tools 36.1.0, platforms android-36, NDK 29.0.14206865, CMake 3.22.1

## Files outside F:\PuzzleburyInn (unavoidable / standard)
- `C:\Users\pc\.android\` (~260 MB): Google's Android CLI unpacks itself here (`bin\android-cli.exe`, `cli\`). Analytics is opted out (`analytics.settings` hasOptedIn=false). adb also keeps its USB-debugging key pair (`adbkey`) here, the standard location. Safe to delete when the project is finished; it is re-created on demand.
- Note: `sdkmanager` is deprecated and forwards to the Android CLI (`android sdk install ...`). Do not include `cmdline-tools/latest` in an install run: it tries to overwrite its own running exe and aborts the whole run.

## Phone deploy (verified 2026-12-21)
- Device: Samsung S22 Ultra SM-S908U, Adreno 730, screen 1440x3088, game view 1080x2316.
- Phone settings: Developer options on, USB debugging on, Auto Blocker off, USB mode "Transfer files".
- Deploy: double-click `F:\PuzzleburyInn\deploy.cmd` (or run toolchain\scripts\deploy.ps1). ~25 s build+install+launch.
- deploy.ps1 gotchas fixed: adb server must be started detached (else callers hang on inherited handles);
  install uses --no-incremental (incremental leaves a streaming adb helper running).

## Android emulator (checked 2026-12-21)
- Not usable yet: the emulator needs the Windows feature "Windows Hypervisor Platform"
  (HypervisorPlatform), which is Disabled here (Hyper-V and VirtualMachinePlatform also Disabled;
  VBS is running, so AEHD can't be used either). Enabling it needs admin + a reboot, so it was not
  done during the unattended run.
- To enable later (admin PowerShell, then reboot):
  `Enable-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -All`
  then `android sdk install emulator "system-images;android-24;default;x86_64"` (and a recent
  image), and export an extra x86_64 build for it (the shipped APK is arm64 + armv7 only).
- Meanwhile compatibility is checked on desktop at several phone/tablet/foldable shapes
  (docs/QA.md) plus the S22 Ultra.
