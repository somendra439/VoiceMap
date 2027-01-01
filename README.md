# VoiceMap

*Hear a place through short voice stories.*

**In Development · Android · v0.1.0-alpha source preview**

Text reviews can describe a neighborhood but miss how it sounds. VoiceMap lets you browse short recordings by approximate area, listen before sharing and keep a take private. The default experience uses six fictional stories, synthetic narration and an illustrated map. There is no public community service.

[View or download the silent Android walkthrough](screenshots/demo.mp4) · [Verification](docs/RELEASE.md) · [Feature catalogue](docs/FEATURES.md) · [Security](SECURITY.md)

## Run without credentials

Use Flutter 3.44.8 with Dart 3.12.2, Temurin JDK 25, Android SDK platform 36, platform tools and an Android target (tested on API 36). The first build needs internet for packages and Gradle. Review any SDK terms yourself. No account, token, model, Node, Python or environment file is required.

```sh
cd app
flutter pub get --enforce-lockfile
flutter devices
flutter run -d emulator-5554
```

Substitute the ID of your running emulator or phone. See the [Windows JDK workaround](VERIFICATION.md#run-locally) if Android Studio selects a broken runtime.

1. On **Explore**, filter by category, tap a pin or open **List view**, then play a story. Try **Sample speech** in Details with an installed offline voice.
2. On **Record**, tap the microphone to request permission. Stop within a minute or wait for auto-stop. Preview, pause, seek and save a private draft.
3. Reopen **My voices** after restarting. Delete a draft only if you intend to remove its files. **Privacy & settings → Reset demo** restores sample settings and leaves recordings intact.

## Android gallery

The video shows the standalone app in motion followed by labeled stills of optional local services. These Android screenshots come from release testing and earlier feature checks. The recording trace shows silent emulator input. Preview bars show playback progress. All posts, test speech and locations shown are synthetic.

| Explore | Recording | Preview | Device speech |
|---|---|---|---|
| ![Demo pins](screenshots/v1-explore.png) | ![Timer with silent input](screenshots/recording.png) | ![Paused preview](screenshots/preview-paused.png) | ![Installed voice controls](screenshots/phase08-ready.png) |

| Optional local backend | Private transcription | Reviewed insights |
|---|---|---|
| ![Pending synthetic submission](screenshots/phase05-pending.png) | ![Machine transcript with a recognition error](screenshots/phase06-completed.png) | ![Corrected train announcement and generated insights](screenshots/phase07-result.png) |

## How it works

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

Flutter uses small ChangeNotifiers and a Kotlin platform channel. Drafts use AAC in M4A files and app-private metadata. Location is optional and snapped to roughly 1 km cells. A coarse area and a voice can still identify someone. [Architecture and authorization](docs/ARCHITECTURE.md) · [Engineering decisions](docs/DECISIONS.md)

## Optional paths

- **Firebase Emulator Suite** — Install Node 26, npm, JDK 25, FFmpeg and FFprobe. In `backend/` run `npm ci --ignore-scripts`, `npm --prefix functions ci --ignore-scripts` and `npm start`. From `app/` run `flutter run -d emulator-5554 --dart-define=FIREBASE_EMULATORS=true`. Use only synthetic audio. Confirmed submissions stay pending until trusted test approval. [Loopback setup and workflow](VERIFICATION.md#start-the-backend)
- **Local AI** — On Windows use Python 3.13, uv, PowerShell 7.4+ and curl. Follow [speech setup](VERIFICATION.md#optional-setup-on-windows) and [Ollama setup](VERIFICATION.md#optional-ollama-setup) before starting the suite. Request transcription, correct mistakes, confirm the review and select **Generate Insights**. Summary, tags, category suggestion and follow-up question stay private. Android TTS uses eligible installed voices. No hosted OpenAI or ElevenLabs integration.
- **Mapbox** — The SDK is a build dependency. Only an authorized public token enables the live path. See [configuration, cost and privacy](VERIFICATION.md#explore-with-or-without-mapbox) and the documentation-only [.env.example](.env.example). Rebuild without defines to return to standalone. Live rendering is unverified.

## Verification and limits

From `app/`, run `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, `flutter test -r expanded` and `flutter build apk --debug`. From `backend/` with the suite stopped, run `npm test`. The [release checks](docs/RELEASE.md) include 52 passing Flutter tests and 21 passing backend tests with optional local models enabled.

English recognition can be wrong. Hindi and Hinglish transcription failed quality checks. Local summaries often repeat the source. Hindi speech needs an installed voice and mixed pronunciation was poor. Device startup varies. No production deployment, public posting or moderation service is available.

## Next steps and rights

[V2 plans](docs/ROADMAP.md) include onboarding, phone verification, a redesigned map, voice replies and accessibility improvements. [Changelog](CHANGELOG.md) · [All rights reserved](LICENSE) for original work · [Third-party notices](THIRD_PARTY.md)
