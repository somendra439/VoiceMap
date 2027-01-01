# Decision log · provisional

## D12 · Device speech (J03, J06, M09, M14)

Use the Android platform channel already available to VoiceMap. Native [TextToSpeech](https://developer.android.com/reference/android/speech/tts/TextToSpeech) exposes [voice requirements](https://developer.android.com/reference/android/speech/tts/Voice) and [utterance events](https://developer.android.com/reference/android/speech/tts/UtteranceProgressListener) directly. No Flutter plugin or hosted provider is needed. Filter [missing voice data](https://developer.android.com/reference/android/speech/tts/TextToSpeech.Engine#KEY_FEATURE_NOT_INSTALLED) before setting the voice because selection may initiate a download. Require a trusted installed engine. Metadata alone cannot establish third-party network behavior.

Give users separate language and speed controls. Hinglish is mixed content read by one selected voice. No translation or automatic language switching. Recheck private authorization via the existing owner endpoint. This requires emulator connectivity even though speech synthesis runs locally. Standalone fixtures remain independent of that service.

## D11 · Review before generation (J05–J06, J09, M11–M13)

The Phase 06 language errors make auto-generation risky. Require an explicit review even when the machine text looks right. Store corrections separately and keep their version on the private owner link. One transactional invalidation is simpler than synchronizing public and private copies. Retain the voice's existing category. The model only suggests a category.

Use the already installed Ollama executable with its own loopback listener and ignored project model store. The machine had about 2.35 GiB available at inspection. Existing local models occupied 5.2 GB and 17 GB on disk. Start with the [1.7B Q4_K_M release](https://ollama.com/library/qwen3:1.7b), one shared worker slot and a short warm interval. A larger model would increase pressure alongside the emulators. No 4B comparison was performed.

Use [structured output](https://docs.ollama.com/capabilities/structured-outputs) and independent application validation. A schema can enforce shape, while unsupported claims and injection still require scrutiny. A single stateless call keeps review provenance clear. No orchestration framework, conversational memory or autonomous actions.

## D10 · Local transcription (J05–J06, J09, M11)

Use multilingual base with CPU INT8 and automatic detection. The installed runtime supports it, and measured short English inference fit the host. The quality problems with synthetic Hindi and code switching argue against switching to tiny. See the [measurements and failures](../VERIFICATION.md#phase-06-verification).

Use one isolated process per uncached request. The local model loads each time, costing roughly five seconds including inference on these fixtures. The process releases memory on exit. For occasional, explicit requests this avoids running a persistent service, retaining audio between jobs or coordinating worker lifecycle across emulator restarts. Keep the shared lease and private result cache. Reconsider a warm worker only after measuring repeated demand.

Keep transcripts on the private owner link because approved voice documents allow authenticated reads. A post's moderation status must never confer transcript access. No hosted inference or external fallback.

## D9 · Phase 05.1 interrupted saves (J05, M06–M10)

Reuse the temporary metadata as a save journal. The two file renames can be interrupted independently. Startup now completes identifiable transactions and preserves ambiguous files, trading some private disk space for a lower risk of losing speech. Adding a database would still require reconciliation with the external audio file. See [recovery semantics](ARCHITECTURE.md#phase-051-android-draft-recovery).

Evidence reviewed for Phase 01. Documentation establishes candidate compatibility. No VoiceMap package resolution, live API test or vendor selection is final.

## D1 · Flutter state and platform

Start Android-first with the Phase 00 Flutter 3.44.8 and Dart 3.12.2 installation. [Flutter recommendations](https://docs.flutter.dev/app-architecture/recommendations) support a view and view model split with ChangeNotifier as one option. [Provider versions](https://pub.dev/packages/provider/versions) list 6.1.5+1 with minimum Dart 2.12. Try constructor wiring first, then Provider for shared lifetimes and selective rebuilds if it resolves cleanly. A larger state framework adds learning and migration cost. Revisit after profiling and tests for leaked listeners. Lock dependencies only after combined Android builds.

## D2 · Map and place

[Mapbox Flutter requirements](https://docs.mapbox.com/flutter/maps/guides/) list Android SDK 21, Flutter 3.22.3 and Dart 3.4.4 as floors. The test environment clears these. Verify final plugin constraints, native rendering, attribution, telemetry and [public token handling](https://docs.mapbox.com/flutter/maps/guides/install/) before adoption. A bundled schematic map trades geographic fidelity for reliable offline testing without [monthly active user charges](https://docs.mapbox.com/flutter/maps/guides/pricing/). Live area selection sacrifices distance accuracy to avoid collecting precise pins. Test boundary ambiguity and sparse neighborhoods before choosing real areas. Follow [Android approximate location guidance](https://developer.android.com/develop/sensors-and-location/location/permissions/runtime).

## D3 · Audio and AI

[Android media formats](https://developer.android.com/media/platform/supported-formats) and [OpenAI file transcription](https://developers.openai.com/api/docs/guides/speech-to-text/) support an M4A path. The proposed upload cap is below the documented 25 MB limit. Prefer compressed speech over PCM to reduce transfer. Verify the actual recorder, MIME type, decoder, interruption handling and [microphone permission](https://developer.android.com/media/platform/mediarecorder) on hardware.

**Model selection is open.** The [OpenAI deprecation schedule](https://developers.openai.com/api/docs/deprecations) lists requested GPT-4o for shutdown on January 14, 2027 and Whisper (`whisper-1`) on February 26, 2027. Do not build a new dependency on those IDs. Evaluate the documented `gpt-transcribe` path and a supported [Responses API](https://developers.openai.com/api/docs/guides/text/) model, including the listed GPT-4o successor `gpt-6-luna`. Seek approval before substitution. Compare errors on consented multilingual fixtures, unsafe tags, latency, [retention](https://developers.openai.com/api/docs/guides/your-data/) and [cost](https://openai.com/api/pricing/).

[ElevenLabs create speech](https://elevenlabs.io/docs/api-reference/text-to-speech/convert) supports MP3. Prefer an approved stock voice to cloning. Request only after text review and user action. Verify rights, language, [model constraints](https://elevenlabs.io/docs/models) and [character pricing](https://elevenlabs.io/pricing/api) before selecting a model. Caching reduces spend but creates additional deletion obligations.

## D4 · Backend and access

Use a single Firebase project per approved environment with [anonymous Auth](https://firebase.google.com/docs/auth/flutter/anonymous-auth) and [callable Functions](https://firebase.google.com/docs/functions/callable). A server boundary adds latency compared with direct reads but keeps ownership and moderation metadata private. [Firestore server clients bypass rules](https://firebase.google.com/docs/firestore/security/rules-conditions). Validate server permissions and [Storage conditions](https://firebase.google.com/docs/storage/security/rules-conditions) independently. Revisit if measured reads or response times exceed budget.

Use the [Emulator Suite](https://firebase.google.com/docs/emulator-suite/install_and_configure) before [FlutterFire configuration](https://firebase.google.com/docs/flutter/setup). Node 22 is a [Functions runtime candidate](https://firebase.google.com/docs/functions/manage-functions). Local CLI success under Node 26 provides no runtime guarantee. [Storage requires Blaze](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024). No billing or account access is approved.

## D5 · Comparable product review

Public descriptions only. No hands-on comparison, adoption claims or market uniqueness inference. These lessons are design hypotheses.

| Source | Described behavior | Implication to test |
|---|---|---|
| [Peeps World](https://www.peepsworld.com/) | City map of voice memos with exact placement | Can a shared area preserve relevance without a precise marker? |
| [Bubblic](https://www.bubblic.app/) | One-time location provides conversational context for public voice messages | Explain audience and location use before capture. |
| [VoisMapp](https://voismapp.com/en/) | Location, recording and placement form a short posting flow | Keep the sequence brief while retaining a clear privacy preview. |
| [Soundspot](https://apps.apple.com/in/app/soundspot-voices-on-the-map/id6832010455) | Proximity encourages walking closer to listen | Allow playback from an area list without approaching a stranger's location. |
| [Yik Yak](https://apps.apple.com/us/app/yik-yak/id1573043816) | Anonymous community posts and conversations | Test report discoverability before considering replies or messages. |

Revisit these assumptions after the [first usability trial](PRD.md).

## D6 · Phase 03 Android audio

For J03 and J05, Dart 3.12.2 clears the declared Dart minimums for [record 7.2.0](https://pub.dev/packages/record/versions) (3.12), [just_audio 0.10.6](https://pub.dev/packages/just_audio/versions) (3.6) and the already locked [path_provider 2.1.6](https://pub.dev/packages/path_provider/versions) (3.10). No alternate plugin build was attempted.

[RecordConfig](https://pub.dev/documentation/record/latest/record/RecordConfig-class.html) supports AAC and amplitude is available through record. For Android, a small [platform channel](https://docs.flutter.dev/platform-integration/platform-channels) gives direct access to [MediaRecorder](https://developer.android.com/reference/android/media/MediaRecorder) native duration limits and activity pause handling. It also returns the private no-backup directory. This avoids a separate path dependency in application code. Revisit the native bridge before adding another platform.

Reuse the locked [audioplayers](https://pub.dev/documentation/audioplayers/latest/audioplayers/AudioPlayer-class.html) player for device files, asset playback, seek and completion. A second player library would duplicate lifecycle and focus management. Keep one JSON sidecar per recording, with generated file names and metadata committed last. This is simple for small collections. Reconsider indexing if measured startup latency warrants it.

## D7 · Phase 04 discovery (J01–J03, M01–M05, M16, M19–M20)

Keep the illustration as the credential-free renderer. Suppress Mapbox AndroidX startup entries in standalone builds and create a native dark map only with a public token. Removing startup metadata alone still triggered a Mapbox registration error on Android. MainActivity therefore registers only audio, its JNI support and location for standalone builds. Review that list when adding plugins. Live builds use normal generated registration. Keep the SDK attribution controls. One point manager updates changed markers. The controller lives for the mounted Explore view and is released on exit. A timeout or load failure restores sample browsing.

Use one coarse geolocator fix instead of a continuously updated device layer. The same latitude-adjusted cell model handles camera and sample positions. Collapse the polar bands and canonicalize the antimeridian. This trades some distance accuracy for reduced precision. A bounded linear scan with a sorted result list is adequate for five geotagged fixtures. The async nearby repository boundary allows a later backend without adding an index today. Never trust client snapping for public data.

## D8 · Phase 05 local Firebase

Keep the debug backend behind a compile-time opt-in. Reviewed [FlutterFire setup](https://firebase.google.com/docs/flutter/setup) and package metadata for firebase_core 5.3.0, firebase_auth 7.2.0, cloud_firestore 7.3.0, firebase_storage 14.2.0 and cloud_functions 7.2.0. Their declared Dart 3.12 and Flutter 3.44 minimums fit the host. No native FlutterFire build was attempted. Use Dart HttpClient for [Auth REST](https://firebase.google.com/docs/reference/rest/auth) and [HTTP Functions](https://firebase.google.com/docs/functions/http-events) instead of initializing mobile SDKs or exposing direct writes. This keeps the Android standalone startup and Dart dependency graph unchanged. The trade-off is a small explicit session and retry implementation.

Pin firebase-tools 16.0.1 separately from firebase-functions 7.4.1 and firebase-admin 14.7.0. Use existing FFmpeg tools instead of an additional binary package. Keep [Auth](https://firebase.google.com/docs/emulator-suite/connect_auth), [Firestore](https://firebase.google.com/docs/emulator-suite/connect_firestore), [Storage](https://firebase.google.com/docs/emulator-suite/connect_storage) and [Functions](https://firebase.google.com/docs/emulator-suite/connect_functions) on loopback. Deny direct writes because [Firestore rules](https://firebase.google.com/docs/firestore/security/rules-conditions) and [Storage metadata conditions](https://firebase.google.com/docs/storage/security/rules-conditions) cannot validate decoded duration. No Firebase production readiness is implied.

## D13 · Source preview (J01–J03, J05–J06, M01–M14)

Keep the source release independent of paid services. Preserve the original app version and identify the portfolio checkpoint separately. Replace the prototype Windows voice clips with locally synthesized eSpeak NG narration from the same scripts. Duration matching preserves the UI fixtures. This trades naturalness for a reproducible source of synthetic speech without redistributing engine data. Keep private device evidence and raw logs outside Git.

A cold Functions discovery timeout caused missing emulator endpoints. Allow 60 seconds for local CLI discovery in the isolated runner. This does not change API deadlines or authorization. Keep the locked CLI isolated while its audit findings remain open.
