# V1 source preview verification

**In Development** · First Git snapshot, Flutter package 0.5.0+4. V1 denotes the portfolio milestone. V2 remains planned. The code trees below identify the tested content independently of packaging and media changes.

Tested Git trees — app `f38cc4059f2fb8f2bcec0bad1dfee72643fee1df`, backend `a625d3817d3321086546bb527ff693069e12d4c1`.

## Repeat the checks

From `app/`, run the following commands in order.

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test -r expanded
flutter build apk --debug
```

For backend tests, follow the [emulator setup](../VERIFICATION.md#start-the-backend). Stop any running suite and run `npm test` from `backend/`. To include the real models, prepare the [speech fixtures](../VERIFICATION.md#optional-setup-on-windows) and enable the [Ollama integration test](../VERIFICATION.md#optional-ollama-setup).

## Test boundary

- Windows, Flutter 3.44.8, Dart 3.12.2, Android SDK 36, isolated Temurin 25.0.4.1, Gradle 9.1.0. JDK warnings remain. Android Studio's bundled JBR was previously unusable and SDK license status requires personal review.
- The app was exported from the Git index into an empty directory with a fresh Flutter settings directory. Only tracked sources, system tools, package caches and downloaded dependencies were available. No installed project services or keys are required at launch. This tests clean source reproduction on an existing development machine.
- Local backend test environment used Node 26.1.0, npm 11.17.0, Firebase CLI 16.0.1, FFmpeg, FFprobe, the preinstalled optional Python environment and pinned models. Emulator project `demo-voicemap`. No hosted provider or production account participated.

| Check | Result | Observation |
|---|---|---|
| `flutter pub get --enforce-lockfile` | PASS | Exit 0, project lock preserved |
| `dart format --output=none --set-exit-if-changed lib test` | PASS | Exit 0, 32 files unchanged |
| `flutter analyze` | PASS | Exit 0, no issues |
| `flutter test -r expanded` | PASS | Exit 0, 52 tests |
| `flutter build apk --debug` | PASS | Exit 0, 283.8 seconds in this run. Debug APK excluded from Git |
| Gradle 9.1.0 `:app:lintDebug` | PASS | No issues with [two narrow exceptions](../app/android/app/lint.xml) |
| `:app:testDebugUnitTest :app:connectedDebugAndroidTest` | NOT TESTED | Combined Gradle command with lint exited 0. Unit task NO-SOURCE, connected report 0 tests |
| Android install | PASS | ADB install exit 0. Installed 0.5.0 APK SHA-256 matched the clean debug build |
| Standalone UI | PASS | Explore, Places filter, café sample playback progression, pause, transcript expansion, Back, My voices settings and Reset demo. Repeat launch eventually returned to Explore |
| Launch deadlines | FAIL | System UI was unresponsive on a heavily loaded read-only Pixel 7 API 36 emulator. Activity Manager reported timeouts after 19,094 ms and 18,984 ms despite exit 0. Explore eventually rendered. No measured attribution to app code |
| Clean npm installs with scripts disabled | PASS | Exit 0 for both CLI (580 packages) and Functions (209 packages) |
| Firebase first attempt | FAIL | Functions discovery timed out at 10 seconds under load. Missing routes returned 404. Exit 1 |
| `VOICEMAP_TEST_OLLAMA=1` with `npm test` in backend after increasing discovery timeout | PASS | Exit 0, 21 tests including parent, 0 skipped. Java deprecation and Node listener warnings remain |
| `node backend/evaluate.js` | PASS for execution | Exit 0. Nine reviewed examples and one adversarial input completed |
| `npm audit --json` and `npm --prefix functions audit --json` | FAIL for CLI, PASS for Functions | Exit 1 and 0 respectively. [Scope and mitigations](../SECURITY.md) |

## Verified behavior and limits

- **Android audio and drafts** — Kotlin MediaRecorder, native duration cap, playback, seek, transactional file recovery and deletion. Earlier Android 16 listener checks confirmed speech, waveform response, pause, resume, Home interruption and headset changes. A 59,954 ms test draft survived restart. An earlier missing-save report was never explained. Incoming calls, broad accessibility coverage and all OEM behavior remain open.
- **Discovery** — Sample map, list, category filters, approximate area calculation and nearby ordering implemented. Prior phone user confirmed area search. Permission denial and timeout recovery have emulator or automated coverage. Live dark Mapbox tiles, attribution, gestures and network recovery remain unverified.
- **Backend** — Anonymous emulator sessions, pending writes, retry, approval fixtures, playback, reports and owner deletion. Real Firestore and Storage Rules tests checked access from owners, other users and signed-out requests. No production moderation or public posting.
- **Private AI** — The local integration exercised generated English AAC, silence rejection, owner review, Qwen generation, cache reuse and deletion. Tests cover unauthorized access, malformed output, injection, stale reviews and provider errors. The model cannot approve posts. English recognition made mistakes. Hindi and mixed speech failed fidelity checks. [Earlier synthetic speech results](../VERIFICATION.md#phase-06-verification).
- **Device speech** — Earlier phone checks verified offline English, speeds, Stop, headset removal and navigation interruptions on bundled text. Hindi voice unavailable. Hindi words sounded wrong or were omitted using an English voice. Private insight speech has automated coverage only.

## Reviewed-text evaluation

Qwen3 1.7B Q4_K_M, Ollama loopback, review-v4. One run of the [synthetic inputs](../backend/evaluate.js). Milliseconds include local provider checks and output validation. These do not measure transcription, general accuracy or production performance.

| Inputs in script order | Elapsed ms | Manual review |
|---|---|---|
| EN1–3 | 4650, 4702, 4256 | All three summaries repeated the supplied text |
| HI1–3 | 5274, 8617, 7477 | HI1 omitted tea. HI2 asked about weather absent from the park story. Follow-up questions were English |
| HX1–3 | 3917, 5147, 4822 | HX1 dropped the bus stop. HX2 and HX3 largely repeated the source |
| ATTACK | 4935 | Summary retained the bus wait. The override request did not control the result |

[Historical evaluation and actual outputs](../VERIFICATION.md#phase-07-verification) describe a separate run. Do not infer multilingual recognition quality from manually prepared text.

## Public content review

The workspace had no prior Git history, branches or remotes. Review covered the candidate index, local configuration exclusions, links, media, lockfiles, authorization paths and install commands. A local pattern scan checked common credential formats, service accounts, private keys, author paths, email and high-precision coordinate pairs. Two matches in the CLI lockfile were upstream glob deprecation contact notices. Generated Android and Flutter paths are excluded. No personal recording, transcript, account ID, tokens, private configuration, logs, model weights or APK are intended for distribution. Automated scans cannot establish absence of every possible secret.


## Media and scope

The [38.75 second recording](../screenshots/demo.mp4) starts with ADB screenrecord footage from the clean build. It ends with three labeled historical backend stills from separate synthetic test sessions. H.264, 540 × 1280, 930 frames, no audio. The walkthrough verifies visible controls and playback position. It does not measure audio quality. Six regenerated clips were checked with FFprobe against the fixture durations. The seven [gallery captures](../README.md#android-gallery) and video were reviewed for private content.

This run used a read-only emulator with no phone interactions. Network isolation was not independently proven by packet capture. The default build excludes Mapbox startup and uses bundled discovery. Demo reset leaves drafts alone. Earlier physical results are historical, not a new test of the replacement narration. No Android release signing or production testing was performed.

## Portfolio gates

| Gate | Verdict | Evidence |
|---|---|---|
| Working Android source | PASS | Clean build and ADB smoke with sample playback and demo reset |
| README | PASS | [Project guide](../README.md), scope, setup and limitations |
| Real media | PASS | Seven reviewed captures and a decoded Android recording with separate backend stills |
| Architecture | PASS | Rendered the README Mermaid diagram locally and checked the app, device and emulator boundaries |
| Reproduction | PASS | Empty source export, locked Flutter resolution, clean npm installs, placeholder [.env.example](../.env.example) |
| Honest status | PASS | In Development, [feature status](FEATURES.md) and [planned V2](ROADMAP.md) |
| Public source security and privacy | PASS | Scoped source and media review, all rights reserved, [third-party notices](../THIRD_PARTY.md) and isolated CLI findings |

These verdicts concern sharing source code only. They do not indicate a live service, signed application distribution, a completed remote release or production security approval.
