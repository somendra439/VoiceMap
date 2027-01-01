# VoiceMap architecture

## Phase 08 Android speech

J03, J06, M09, M14. Voice Details shows a [speech panel](../app/lib/features/speech_panel.dart) for labeled standalone examples and completed owner insights. Neither playback nor opening a post initializes TTS. Only an explicit Listen action submits text. For private results the existing authenticated transcript read must still return the same original, review, revision, completion state, summary and response. A failed check prevents speech. Revalidation every three seconds during private speech stops playback on a mismatch or a two-second timeout. Remote changes can take several seconds to detect. Local edits, deletion, leaving details and app suspension interrupt speech directly.

The [controller](../app/lib/features/speech.dart) uses idle, initializing, ready, speaking, stopping, unavailable and error states. A unique utterance ID filters late callbacks. The [native bridge](../app/android/app/src/main/kotlin/dev/voicemap/voicemap/SpeechBridge.kt) initializes Android TextToSpeech asynchronously with a ten-second initialization deadline. It filters out network and uninstalled voices before selection and checks the active voice again. English and Hindi prefer India locales and then higher quality within the selected language. No cross-language fallback. The 500 UTF-16 unit limit is checked on both sides. The engine is reused until the panel or activity releases it.

The existing playback queue coordinates handoff. Starting playback or capture interrupts speech. Capture blocks new requests. Speech releases the current player and requests transient Android audio focus. Focus loss, becoming-noisy broadcasts and activity pause stop output. Android utterance callbacks drive start, completion and error indications. The revalidation interval does not simulate progress. Debug diagnostics contain elapsed milliseconds and voice counts only. No synthesized audio file, Storage upload, new backend endpoint or speech permission is used.

## Phase 07 reviewed insights

J05–J06, J09 · M11–M13. Only **My voices** gives a submitted voice the review and generation callbacks. The Flutter details panel keeps the original, edit buffer and saved review distinct. The backend decides eligibility independently. There is no manual fallback for rejected speech. The local and sample paths never create an inference client.

1. The owner opens details. A read of `/transcript` returns eligible speech, the current review and a safe projection of the current insights. There is no automatic review or generation.
2. **Confirm reviewed transcript** posts the original, correction, previous revision and explicit confirmation to `/review`. A transaction checks authentication, ready ownership, successful speech, matching audio fingerprint, exact machine text and revision. Reviews require eight letters or digits and at most 1,600 UTF-16 units. Unchanged reviews retain the cache. Editing replaces the review and removes the old result atomically.
3. **Generate Insights** posts only the voice id and saved revision to `/insights`. The server reads the current reviewed text. The cache key combines its SHA-256, pinned model identity and prompt version within this owner's post. The shared 130-second Firestore lease serializes inference with transcription. Existing work returns processing. Other jobs can retry when the slot is free. After navigation or an interrupted response, refresh reads saved state.
4. The [local provider](../backend/functions/ollama.js) checks the installed digest on loopback before sending any text. It sends one chat request with a fixed system message, a JSON-encoded user data field, no tools, reasoning off and a constrained schema. No recording, author id, area, other posts, history or credentials enter the prompt. Only trusted local runtimes are supported. The endpoint is plain HTTP, so loopback and a trusted machine are necessary. The local Ollama process has its normal OS permissions. The model has no application tools or filesystem interface.
5. The server rejects redirects, malformed or oversized output, unsupported fields, duplicates in tags, unknown categories and invented numeric digits. It cannot prove semantic truth. Valid text is displayed as plain text. It never sets category, visibility or moderation, and never authorizes an operation. A finishing transaction rechecks the lease, job, ownership and review revision. A late result cannot restore deleted data or overwrite a newer review.

Private `owners/{id}.review` stores reviewedTranscript, transcriptReviewedAt, originalHash and revision. The sibling insights map stores insightsStatus, modelIdentifier, promptVersion and sourceTranscriptHash. Pending jobs have a lease token and deadline. Completed jobs store summary, tags, suggestedCategory, contextualResponse and generatedAt. Failures expose only sanitizedErrorCode. Reads distinguish review_required, not_requested, processing, completed, failed and unavailable. Direct access remains denied. Deletion hides the link before removing the object and private record. Public reads, including approved posts, never join these maps.

An alternative adapter could implement the same modelIdentifier, promptVersion and generate contract. A hosted adapter would require separate transfer consent, data handling review and approval. No hosted fallback exists.

## Phase 06 private transcription · J05–J06, J09, M11

The Android details view sends a read-only POST to /transcript for the owner's emulator submission. Only **Transcribe audio** or **Retry transcription** invokes /transcribe with consent. Public summaries, local drafts and demo fixtures have no transcription callback. Authentication, account, ownership and ready state are required even for approved voices. No client can choose a model, path, transcript, status or owner.

1. Submit computes the SHA-256 of the validated compressed bytes and saves it on the private owner link. Legacy uploads without a digest are ineligible. New processing needs an explicit submission with valid audio. No migration runs on startup.
2. A Firestore transaction reserves runtime/speech for one job across emulator workers. The lock contains a random job ID and expiration only. A duplicate sees processing, other work sees busy. A stale job expires after 130 seconds, beyond the 120-second function timeout. The client can refresh state without starting another request.
3. Read the fixed Storage path under a 10-second stream deadline and 1 MiB limit. Recheck the digest, container, codec, decoded samples and stored duration. FFprobe and FFmpeg each have an 8-second limit. Decode mono signed 16-bit PCM at 16 kHz, at most 1,920,000 bytes for inference. Reject replaced or missing media. Reuse a successful result for that owner and post only when the hash and provider/model configuration match.
4. [The Node provider](../backend/functions/speech.js) starts a fixed interpreter and script, with isolated imports, offline flags, no shell, a 75-second deadline and a 64 KiB output limit. No request fields enter command arguments. Only PCM crosses stdin. The worker uses no named audio files or network listener. Input and output are transient in memory. Existing FFmpeg seek support can use its own transient cache. The Windows launcher and its interpreter are targeted on timeout.
5. A second transaction checks the job, owner, digest and ready state again. A delete or expired lease wins. No speech result goes on the public post. Processing never changes moderation. Deletion hides the record first, then removes Storage audio and the owner link including the transcript. On interrupted deletion the link remains inaccessible until cleanup is retried.

Absent speech means not_requested. The private speech map uses transcriptionStatus (processing, completed, failed or unavailable), job and until during processing, sanitizedErrorCode on failure, and transcript, detectedLanguage, transcriptionProvider, transcriptionModel, transcribedAt and audioContentHash on success. A read returns only state, text, language and safe error codes. The Flutter view retains text in memory. Closing it does not cancel consented work.

An optional hosted adapter could implement the same name/model/run boundary on the server. It would require new transfer consent, approved credentials, budget and retention controls, a distinct cache identity and a separate review. No OpenAI API client, key or hosted fallback exists.

## Phase 05.1 Android draft recovery

J05 · M06–M10. Android writes an unsaved preview to private no-backup storage. Save flushes a temporary JSON record containing the expected name, length, modification time and duration, renames the audio, then promotes the JSON. Only then does the UI add the draft. An ordinary rename failure attempts to return the audio to preview. A backend submission uses a separate copy and cannot commit or remove the local draft.

On restart, a valid journal can finish a named save, including an older journal without file statistics. Only a single journal with matching length and modification time can claim the pending preview. These checks help distinguish files, but cannot establish content identity. Ambiguous previews are set aside privately. Unpaired recordings and invalid journals remain private and unlisted for recovery. This can use extra storage. A preview without a journal is still disposable. Missing audio behind a valid final record retains the delete action. This scheme covers interrupted renames, with no guarantee against storage corruption or power loss.

## Phase 05 local backend

**In Development.** Nothing is deployed. This section describes the implemented emulator path (J01–J06, M01–M11, M15–M20). The live design below is provisional. See [local setup and results](../VERIFICATION.md#phase-05-evidence).

```mermaid
flowchart LR
  UI[Flutter screens] --> VM[Library and Capture]
  UI -->|Explicit Listen| Device[Android TextToSpeech]
  VM --> Local[Bundled samples and private drafts]
  VM -->|Debug mode and explicit action| Client[EmulatorApi]
  Client -->|Anonymous sign-up or refresh| Auth[Auth emulator]
  Client -->|Bearer token and POST| API[HTTP function api]
  API -->|Verify identity| Auth
  API --> DB[Firestore emulator]
  API -->|Private M4A| Store[Storage emulator]
  API -->|Validate and decode| Media[FFprobe and FFmpeg]
  Media -->|Verified PCM after consent| Worker[Local Faster-Whisper]
  Worker -->|Bounded JSON| API
  API -->|Owner-confirmed text only| LLM[Loopback Ollama]
  LLM -->|Schema-constrained JSON| API
```

**Boundary.** The standalone composition creates no Firebase client. In test mode, an explicit load or submit obtains one anonymous session shared across simultaneous calls. The ID token is memory-only. The local emulator refresh token lives in Android app-private no-backup storage, separate from draft metadata. It is for disposable tests only. Emulator tokens are unsigned. Local admin access can bypass rules. Use trusted machines and synthetic data only.

### Records and permissions

| Path | Contents | Direct client access |
|---|---|---|
| accounts/{uid} | Server creation timestamp | Authenticated self get |
| voices/{id} | Generated title, category, durationMs, area cell, audioRef, created, status | Authenticated get only if approved |
| owners/{id} | Private uid, write state, updated timestamp, audioContentHash, speech, review and insights | None |
| runtime/speech | One shared inference job token and expiry | None |
| reports/{digest} | Private reporter, voice, reason, server creation timestamp | None |
| audio/{id}.m4a | Private mono AAC-LC in MP4 | None |

[Firestore rules](../backend/firestore.rules) deny all client lists and writes. [Storage rules](../backend/storage.rules) deny every direct transfer. The [function](../backend/functions/index.js) uses Admin SDK access only with demo and local host guards. It enforces authorization separately. No public download URLs are issued.

### HTTP contract

POST to `/demo-voicemap/us-central1/api/{operation}` on the Functions emulator with an anonymous emulator bearer token. JSON unless specified. All failures use a generic response. Invalid input, authentication, ownership, missing records, conflicts, size, type and media validation have distinct status codes. No client chooses the owner or moderation state.

| Operation | Input and result |
|---|---|
| session | Verify account, create its private record once |
| check | X-Draft header returns opaque ID and done flag before sending bytes |
| submit | X-Draft, X-Category (Story, Place or Thought), X-Lat and X-Lon for the selected coarse area, audio/mp4 body. Returns id |
| mine | Up to 30 private owner links joined to post summaries |
| nearby | Numeric lat and lon. Up to 120 approved candidates in a latitude band, no ownership fields |
| audio | id. Owner or approved access, streamed audio, no-store |
| transcript | Post id, owner only. Reads private speech state without inference |
| transcribe | Post id and explicit consent true. Owner only. Validates media and returns a private result |
| review | Owner confirms a bounded correction against the original and previous revision |
| insights | Owner requests generation for the saved review revision. Returns cached or new private fields |
| report | Approved id plus unsafe, spam or other reason. One private report per reporter and post |
| delete | Owner's id. Hide post transactionally, delete object and owner link. Repeated deletion of absent records succeeds |

Save the local draft first. The client validates existence, container prefix, category, size and duration. The function accepts at most 1 MiB, probes one mono 44.1 kHz AAC-LC stream and checks decoded duration against the container and 60-second cap. It rejects known location tags, regenerates the title and snaps the area independently. It never accepts a duration or owner assertion. A digest of user and draft key identifies a retry. A Firestore transaction reserves the write. Files become readable only after the metadata and ownership batch commits. Ordinary failures attempt cleanup. A stale writing lease can be retried after 130 seconds. Playback downloads to a private temporary file, discarded on release or startup.

**Discovery.** The server uses an indexed ±0.046° latitude band and a hard read cap. Flutter applies the existing 5 km Haversine filter, category, distance sort and 30-result limit alongside samples. This is approximate. A busy latitude band can omit nearer posts. Owner lists are capped too. Lists refresh on demand, with camera refresh after explicit opt-in. A changed moderation state may require manual refresh.

**Before any live work.** Require verified identity, abuse limits, cost controls, independent security review, robust media sandboxing and metadata stripping, moderation and consent, reliable orphan reconciliation, pagination, tested geographic privacy and retention policies. A crash during cleanup can leave a private object or deletion marker. Define account erasure for credentials, posts, ownership, audio and report retention. No account deletion or automated moderation is implemented. Approximation cannot guarantee anonymity.

## Earlier live proposal

Planning only. No component is deployed. The [decision log](DECISIONS.md) covers alternatives and compatibility.

### Proposed live composition

Views render immutable snapshots and send actions to screen-scoped ChangeNotifiers. ViewModels own selection, busy states and recovery. Repositories coordinate data, cache and retries. Services wrap device audio, map rendering, storage and provider APIs. Compose dependencies once at startup with constructors and optional Provider. Observe progress only in the player. Dispose streams with the screen. No separate domain layer, service mesh or use-case classes.

```mermaid
flowchart TD
  subgraph Phone["Android device"]
    UI["Four views"] <--> VM["Screen ViewModels"]
    VM <--> Audio["Recorder and player · temporary files"]
    VM <--> Repo["Session and voice repositories"]
    Repo <-->|demo only| Local["Local fixtures and resettable state"]
    UI <-->|demo map| Map["Bundled schematic area"]
    UI <-->|live map| SDK["Mapbox Flutter SDK"]
  end
  subgraph Trust["Firebase project · restricted access"]
    Auth["Anonymous Auth"]
    Fn["Callable Functions · policy and quotas"]
    DB[("Firestore · posts, owners, jobs, reports")]
    Blob[("Storage · private staging and audio")]
    Fn <--> DB
    Fn <--> Blob
    Fn -->|verify identity| Auth
  end
  Repo <-->|live session| Auth
  Repo <-->|live authenticated requests| Fn
  Repo <-->|authorized media bytes| Blob
  SDK <-->|viewport and tiles| MB["Mapbox"]
  Fn <-->|audio or transcript| OA["OpenAI"]
  Fn <-->|approved answer text only| EL["ElevenLabs"]
```

Demo selects local implementations before SDK initialization, including a local actor, deterministic AI fixtures and simulated reports. Use bundled recordings for a full journey without microphone access. If testing real recording locally, label canned output “Simulated example, unrelated to your audio”. Reset erases local changes. Separate data stores by mode. Never upload demo data on mode change.

## Proposed live data contract

Server assigns opaque random IDs, UTC timestamps and status. Start at schemaVersion 1. Add optional fields with defaults. Reject unsupported write versions and test older reads before migrations.

| Record | Essential fields and access | Lifetime proposal |
|---|---|---|
| posts/{id} | areaId string, category enum, durationMs integer 1–60000, createdAt, status, transcript and tags. Functions project safe fields only. Nearby excludes transcript. | Pending for review or visible until removal. Expire abandoned pending items after 24 hours. |
| owners/{id} | uid, postId and createdAt. Server only. Index uid and createdAt for My Voices. | Remove on purge. Keep a non-content deletion marker for 7 days to reject late work. |
| jobs/{key} | postId, operation, content version, state, attempt time and private result reference. Unique per operation and version. | Keep successful transcript with post. Expire optional answer and speech after 7 days or earlier on deletion. |
| reports/{key} | postId, reporter UID, reason enum, time and review state. Unique per reporter and post. Reviewer-only access through Functions. | Proposed 30 days after closure, subject to safety and retention review. |
| Storage objects | Immutable staging/{uid}/{requestId}, private originals and speech keyed by post and version. No public URLs or embedded position metadata. | Sweep failed staging within 24 hours. Purge published assets with the post. |

Use predefined broad areas, initially synthetic. If requested, resolve foreground approximate location on device to an area and discard the fix. Offer manual choice. Show shared area centers, never random offsets from a home. Suppress or merge sparse areas before launch. Location history is unnecessary. A map provider can still see viewport requests. Review telemetry and attribution.

Nearby queries use selected area plus at most eight adjacent IDs, published status and newest first, limit 30. Index status, areaId and createdAt. Debounce 350 ms after camera idle, skip unchanged areas and discard stale responses. Filter categories within the returned set and explain that scope. Require narrower selection at wide zoom. No map-wide listeners or autoplay.

## Proposed live publish, retry and delete

1. J05 records mono AAC-LC in M4A, targeting 64 kbps (about 480 kB for 60 s before container overhead). Preview stays local until consent. Clear files on discard, confirmed upload or abandoned session cleanup.
2. J06 calls beginUpload with a random requestId. Derive UID from authenticated context. Reserve one post per UID and requestId transactionally. Permit create-only staging for that owner and reservation, constrained by size and MIME type. Validate actual format, decoded duration and metadata server-side before processing. Deny client writes to publication, ownership, jobs and review state.
3. Finalize checks the reservation and returns the existing state on repeat. Example payloads below omit transport credentials.

```json
{
  "request": {"requestId":"req_demo_01","areaId":"area_west","category":"tips","durationMs":12000},
  "accepted": {"postId":"post_demo_01","status":"pending"},
  "error": {"code":"LIMIT_REACHED","retryAfterSeconds":60}
}
```

4. Claim a versioned transcription job transactionally before sending audio. Reuse its result for tags and review. Only approved posts enter nearby results. J07 separately claims reply and speech jobs. Use bounded prompts, no tools, no UID or area sent to AI. Treat transcript instructions as untrusted text. Screen output before release. Recheck post status before each write and read.
5. Proposed limits per UID per hour are five uploads, ten AI actions and ten reports with duplicate receipts returned first. Add app attestation, aggregate spend limits and burst controls because anonymous IDs can rotate. Start with 10 s metadata and 30 s provider waits. On timeout query job state. Retry confirmed transient failures twice with backoff. Never blindly resubmit an ambiguous paid call. Mark uncertain outcomes for reconciliation. Deduplication cannot guarantee exactly-once external billing.
6. J08 stores reports separately. J09 compares authenticated UID to the private owner record, marks deleting atomically and denies discovery and new media reads immediately. Storage rules must check current access on each fetch. Stop playback and evict app caches on invalidation. Purge audio, transcript, tags, AI text, speech and temporary objects. Retry failed cleanup until verified, targeting 24 hours. Deletion wins over stale offline writes. External copies, backups and provider retention require separate disclosure and verification.

Default-deny direct Firestore access. Serve projections through Functions. Apply least-privilege IAM and repeat authorization in server code. Test Storage access as owner, another user, signed-out and blocked user. Keep provider credentials in managed server secrets. Never log content or precise positions. Use status codes and random correlation IDs. Live offline mode allows local preview only for new writes. No silent publish queue.
