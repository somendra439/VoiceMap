# VoiceMap · Phase 02B design handoff

**In Development.** The approved file was inspected with Figma design context and rendered screenshots for all four 390 × 844 frames. The supplied layers use text, rounded rectangles, rotated lines and waveform bars. No raster or SVG asset was referenced by the four contexts. The Flutter app renders these elements directly.

| Approved frame | Implementation | Adaptation |
|---|---|---|
| Explore Map · 2:16 | [Explore](../app/lib/features/explore.dart) | Responsive painted street grid, four selectable duration pins and a list alternative. Category chips wrap. No real map or GPS. |
| Record Voice · 2:69 | [RecordView](../app/lib/features/personal.dart) | Idle timer and inactive waveform replace the reference's recording in progress. A crossed microphone explains unavailability. Preview opens a bundled draft. |
| Voice Details · 2:133 | [Details, Player and Wave](../app/lib/features/details.dart) | Position and play state follow the audio player. Bars are illustrative. Expandable text accommodates longer samples. AI and reporting show availability notices only. |
| My Voices · 2:196 | [Mine](../app/lib/features/personal.dart) | Two sample published posts and one private sample draft. Settings exposes a reversible empty state and session reset. |

[Theme and controls](../app/lib/core/design.dart) use Inter, background #101214, surface #1A1E23, raised #252B30, mint #34D399, ink #10251D, text #F4F5F7 and muted #A7B0BA. Primary headings use 29 logical pixels, detail titles 31 and card titles 16. The standard horizontal inset is 24. [VoiceCard](../app/lib/core/card.dart) separates opening a title from starting playback. [Navigation](../app/lib/app.dart) uses real system insets and scrollable content. The device clock, screen corners and system gestures belong to Android. Every screen includes a demo label.

## Implemented boundary

```mermaid
flowchart LR
  JSON[Bundled JSON] --> Repo[DemoRepository]
  Repo --> Library[Library ChangeNotifier]
  Library --> Views[Explore / Record / My voices]
  Views -->|Navigator| Details[Voice details]
  Details --> Player[Local audio player]
  MP3[Bundled MP3] --> Player
```

No cloud adapter is enabled. Six original sample scripts incorporate approved titles and opening copy. That prototype used Windows voices. The public snapshot replaces them with [eSpeak NG output](../THIRD_PARTY.md).

## Verification · 31 December 2026, host clock

Working tree 0.2.0+1, no Git revision. Windows, Flutter 3.44.8, Dart 3.12.2, JBR 25, audioplayers 6.8.1. Ran in `app/` after final layout changes.

| Check | Observed |
|---|---|
| `dart format lib test` | Exit 0, 11 files processed, four reformatted |
| `flutter analyze` | Exit 0, no issues |
| `flutter test` | Exit 0, 8/8 passed. Fixtures and audio presence, filters, draft exclusion, reset, selection, navigation, sample preview, empty state, load retry, list view and 320-wide layout at 160% text. |
| `flutter build apk --debug` | Exit 0, final incremental assembleDebug 37.0 s. Gradle emitted a JDK native-access warning. |
| Install and launch | ADB install -r -t succeeded. Final am start -W returned exit 0 but status timeout at 16.125 s. ActivityTaskManager confirmed display at 24.929 s. The first install also timed out and displayed at 37.474 s. Android System UI showed an unresponsive dialog during the initial run. |
| Offline behavior | Read-only Pixel_7 API 36, airplane mode enabled and Wi-Fi disabled. Pin selection opened the café preview on the first build. Final build showed progress, paused at 0:18 and resumed to 0:24. Settings reset returned to Explore. Emulator shut down after QA. |

The historical APK was a local build artifact.

An isolated copy resolved the lockfile from the local cache. Its first widget run exposed an oversized navigation bar. Constraining its height restored the body and all eight tests passed on retry. Removed an unused test import. This was not a fresh-machine setup test.

Compared Explore, Record, Details and My voices with Figma. These are unedited device captures at 780 × 1688, density 320, equivalent to 390 × 844 logical pixels. Initial inset handling pushed content down. Corrected top spacing, map height, draft button clearance and owned post ordering. All four final screens fit at this size. Variations include Android system bars, extra labels, live playback position, expanded control hit areas and content wrapping.

Remaining checks include audible playback on hardware (emulator audio disabled), interruptions, TalkBack, wider devices, startup reliability and clean-machine reproduction. No live integration, release build, security certification or publication approval. See [remaining limitations](ROADMAP.md).
