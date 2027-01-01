# VoiceMap

*Every place has a voice.*

VoiceMap is an Android app for listening to stories by area and recording private voice notes.

**In Development** · [Alpha release](https://github.com/somendra439/VoiceMap/releases/tag/v0.1.0-alpha) · [Watch the demo (39 seconds, silent)](screenshots/demo.mp4)

## Android gallery

| Explore | Record | Preview | Text-to-speech |
|---|---|---|---|
| ![Illustrated map with story pins](screenshots/v1-explore.png) | ![Recording timer with silent emulator input](screenshots/recording.png) | ![Paused draft preview](screenshots/preview-paused.png) | ![Android voice and speed controls](screenshots/phase08-ready.png) |

These are Android screenshots with synthetic content. The video shows the standalone app, then stills from the optional local backend.

<details>
<summary>Local submissions, transcription and insights</summary>

| Pending submission | Machine transcript | Reviewed text and insights |
|---|---|---|
| ![Private test post](screenshots/phase05-pending.png) | ![Train announcement with a recognition error](screenshots/phase06-completed.png) | ![Corrected time and generated insights](screenshots/phase07-result.png) |

</details>

## Features

- Browse six sample stories on an illustrated map or in a list. Filter by category.
- Search by approximate area without sharing a precise location.
- Record up to 60 seconds, pause or seek during playback, and save or delete local drafts.
- Listen to sample text or private insights with an installed Android voice.
- With the local backend, submit test audio, correct a transcript and request a summary, tags, a category suggestion and a follow-up question.

## Run locally

The standalone demo needs no account, API key or backend. The first build downloads dependencies.

Tested with Flutter 3.44.8, Dart 3.12.2, Temurin JDK 25 and Android SDK 36. Start an emulator or connect an Android phone, then run these commands from a terminal.

```sh
git clone https://github.com/somendra439/VoiceMap.git
cd VoiceMap/app
flutter pub get --enforce-lockfile
flutter devices
flutter run -d emulator-5554
```

Replace `emulator-5554` with your device ID. [Windows JDK setup](VERIFICATION.md#run-locally)

Try **Explore → List view** to play a story. To keep a recording, choose **Record → Save draft**. Find it under **My voices** after restarting. **Reset demo** leaves drafts intact.

## Technology

| Component | Tools |
|---|---|
| Android app | Flutter, Dart, Kotlin |
| Audio | MediaRecorder, audioplayers, Android TextToSpeech |
| Location | geolocator, optional Mapbox Maps SDK |
| Local backend | Firebase Emulator Suite with Auth, Firestore, Storage and Node.js Functions |
| Local AI | FFmpeg, Faster-Whisper, Ollama with Qwen3 1.7B |

Optional setup guides cover [Firebase emulators](VERIFICATION.md#start-the-backend), [transcription](VERIFICATION.md#optional-setup-on-windows), [Ollama](VERIFICATION.md#optional-ollama-setup) and [Mapbox](VERIFICATION.md#explore-with-or-without-mapbox). See [.env.example](.env.example) for configuration names.

## Architecture

```mermaid
flowchart TD
  UI[Flutter views and Dart controllers] --> Demo[Standalone repository · JSON and MP3]
  UI --> Map[Nearby search · approximate area]
  Map --> Location[Optional coarse Android fix]
  Map -. optional .-> Tiles[Mapbox SDK]
  UI --> Audio[Android MediaRecorder and audioplayers]
  Audio --> Drafts[Private local drafts]
  UI --> TTS[Android TextToSpeech · installed voices]
  UI -. debug opt-in .-> Client[Emulator HTTP client]
  Client --> Auth
  Client --> API
  subgraph Local[Firebase Emulator Suite on the development host]
    Auth[Anonymous Auth]
    API[Node.js Functions]
    API --> Auth
    API --> DB[Firestore]
    API --> Store[Storage]
  end
  API -. consent .-> STT[FFmpeg and Faster-Whisper]
  API -. confirmed review .-> LLM[Ollama · Qwen3 1.7B]
```

Drafts stay in app-private storage. Submitting a copy to the local backend requires confirmation. The app rounds location to roughly 1 km cells. A voice or an approximate area can still identify someone.

[Architecture and permissions](docs/ARCHITECTURE.md) · [Engineering decisions](docs/DECISIONS.md) · [Security](SECURITY.md)

## Limitations

- There is no production backend or public posting. Live Mapbox rendering remains unverified.
- English transcription can be wrong. Hindi and Hinglish recognition and pronunciation were unreliable. Generated summaries may repeat the input.
- Emulator launches sometimes timed out before the app appeared. The Firebase CLI has three moderate [audit findings](SECURITY.md#dependency-exposure).

[Test results](docs/RELEASE.md) · [Features](docs/FEATURES.md) · [Roadmap](docs/ROADMAP.md) · [Changelog](CHANGELOG.md)

[All rights reserved](LICENSE) · [Third-party notices](THIRD_PARTY.md)
