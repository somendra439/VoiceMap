# Feature catalogue

**Phase 08 · In Development** — Android speech reads the selected summary or contextual response after an owner check. Bundled English, Hindi and mixed-language sample text is labeled separately. [Verification and device setup](../VERIFICATION.md#phase-08-android-speech). No ElevenLabs integration.

**Phase 07 · In Development** — [Owner review and local insights](../VERIFICATION.md#phase-07-local-insights). The original transcription stays visible. Owners can confirm or correct it and explicitly request a summary, topic tags, a suggested category and a short reflection. Saving a different review clears old insights. Suggestions never edit a voice. No public, hosted or spoken AI output. Phase 06 recognition limitations still apply. [Phase 07 results](../VERIFICATION.md#phase-07-verification) include 43 Flutter tests, 21 backend tests and nine multilingual local runs. Short summaries may repeat the input or omit details.

**Phase 06 · In Development** — M11 adds [private local transcription](ARCHITECTURE.md#phase-06-private-transcription--j05j06-j09-m11) in owner details. Explicit consent, progress, detected language, AI warning, failure, unavailable and retry states are implemented. [Results](../VERIFICATION.md#phase-06-local-transcription) include an English recognition error and unreliable Hindi and Hinglish. No hosted inference, automated tagging, translation or public transcripts.

**Phase 05.1 · In Development** — [Verification matrix](../VERIFICATION.md#phase-051-verification) · [Interrupted-save recovery](ARCHITECTURE.md#phase-051-android-draft-recovery). For J05 and M06–M10, the phone retained the new 59,954 ms recording through cold restart and a failed submission. Retry produced one private pending copy with matching audio and duration. The user confirmed speech, waveform, auto-stop, playback controls, headset routing and disconnect pause. Home interruption was confirmed in Phase 04.1 only. The original missing save remains unexplained.

Deletion of the pending submission left the local draft intact. The disposable draft and all authorized emulator copies were removed. All three originals matched after returning to standalone. The user then independently deleted one, leaving two. Both Android modes launched. Flutter passed 38 tests and the local Firebase suite passed 11 including its parent. Android lint passed with two scoped exceptions. The isolated CLI retains three moderate audit entries. Live providers, incoming calls and production security remain unverified.

**In Development.** Phase 05 adds an opt-in, local Firebase test backend. Standalone samples remain synthetic. No live sharing. See [backend validation](../VERIFICATION.md#phase-05-evidence) and [access controls](ARCHITECTURE.md#phase-05-local-backend). See [setup and verification](../README.md). Live acceptance checks remain in the [PRD](PRD.md). Future entries are candidates without a delivery commitment.

**Phase 05 verification** — 32 Flutter tests passed. Eight local Firebase scenarios plus their parent passed against the actual emulators. Both debug builds ran on the API 36 Android emulator. The synthetic AAC test covered failure, retry, owner playback, session recovery, duplicate prevention, approved discovery, reporting, deletion and preservation of the local draft. Standalone filtering and playback progress worked with Firebase stopped. No live or physical backend validation.

**Phase 04.1 validation** — Flutter analysis, 27 tests and the standalone debug build passed. Three Android 16 phone cold launches succeeded. The approximate area search worked. The user confirmed clear speech, waveform response, timer, auto-stop, playback controls, preview after pressing Home and pause on headset disconnect. The reported new draft was absent from the observed list and file counts. New-save persistence, deletion, call interruption and microphone denial recovery remain open. Physical location denial, disabled services and timeout recovery are untested. Live Mapbox was skipped by request. Android lint failed separately. Live Firebase is blocked. See [results and phone checks](../VERIFICATION.md#phase-041-validation).

Prior [Phase 04 emulator checks](../VERIFICATION.md#phase-04-verification) confirmed the demo, filtering after denial and retry with a one-time grant. Cold launches timed out before Explore rendered.

## MVP · 20 targets

| ID | Area | Target | User outcome | Phase 08 |
|---|---|---|---|---|
| M01 | Discovery | Interactive map | Pan and zoom to choose an area | Interactive illustration and optional dark Mapbox view. Live rendering unverified |
| M02 | Discovery | Approximate pins | Show shared area centers | Sample posts snapped to ~1 km cells. Server enforcement required before sharing |
| M03 | Discovery | Nearby voices | Browse a bounded area list | 5 km Haversine, nearest 30 among samples and bounded approved emulator candidates |
| M04 | Discovery | Category filters | Narrow and clear results | Working on demo data |
| M05 | Discovery | Preview cards | Inspect area, category and duration | Working on demo data |
| M06 | Audio | Microphone recording | Start and stop with consent | Android foreground recording with permission, amplitude and cancel |
| M07 | Audio | 60-second ceiling | Auto-stop and reject overlong uploads | Local guard and emulator validation of container and decoded duration |
| M08 | Audio | Recording preview | Listen, discard or confirm publication | Preview, discard, save or explicitly submit a private emulator copy |
| M09 | Audio | Playback controls | Play, pause, resume and seek | Local, bundled and authorized emulator playback |
| M10 | Audio | Progress | Expose elapsed and total time | Seekable player with position and duration. Playback bars are illustrative |
| M11 | AI | Transcription | Show a labeled machine transcript | Owner-triggered local Faster-Whisper on emulator submissions. Sample transcripts remain fixtures. |
| M12 | AI | Topic tags | Suggest topics from an allowed vocabulary | One to five bounded free-text suggestions on reviewed private voices. No controlled tag vocabulary yet. Sample tags stay hand-authored. |
| M13 | AI | Contextual response | Request a brief AI interpretation | Explicit local generation with summary, suggested category and a reflective question. Check for errors before use. |
| M14 | AI | Spoken response | Request speech for the displayed answer | Android offline voice, manual language and rate, explicit Listen and Stop. Private controls tested with mocked authorization. Physical English sample confirmed. Hindi voice unavailable on test phone. |
| M15 | Privacy | Anonymous Firebase sign-in | Maintain private ownership without a public profile | Lazy anonymous emulator session and private ownership links |
| M16 | Privacy | Location privacy | Choose an approximate area without tracking | Foreground coarse fix. Emulator stores a re-snapped area on confirmed submission |
| M17 | Safety | Report content | Submit a reason and receive a receipt | Report unsafe approved emulator audio with confirmation |
| M18 | Privacy | Delete own posts | Remove publication and related assets | Local drafts and owner-only emulator post deletion |
| M19 | Reliability | Standalone demo | Run and reset a labeled local experience | Demo reset preserves private recordings |
| M20 | Reliability | Loading, empty and error states | Give each state a distinct recovery action | Loading, timeout, labelled fallback, retry and sample reset |

## Future · 40 candidates

| ID | Area | Candidate |
|---|---|---|
| F01 | Discovery | Saved areas |
| F02 | Discovery | Search by place name |
| F03 | Discovery | Filter by language |
| F04 | Discovery | Filter by time of day |
| F05 | Discovery | Curated neighborhood walks |
| F06 | Discovery | Historical area playback |
| F07 | Audio | Trim before posting |
| F08 | Audio | Noise reduction |
| F09 | Audio | Playback speed |
| F10 | Audio | Sleep timer |
| F11 | Audio | Bookmarks within clips |
| F12 | Audio | Offline listening packs |
| F13 | AI | Transcript translations |
| F14 | AI | Area summaries |
| F15 | AI | Search by meaning |
| F16 | AI | Chapter suggestions |
| F17 | AI | Multilingual response voices |
| F18 | Social | Private favorites |
| F19 | Social | Reactions |
| F20 | Social | Voice replies |
| F21 | Social | Collaborative trails |
| F22 | Social | Opt-in creator pages |
| F23 | Social | Shareable collections |
| F24 | Privacy | Scheduled post expiry |
| F25 | Privacy | Voice masking |
| F26 | Privacy | Configurable wider area bands |
| F27 | Privacy | Privacy activity dashboard |
| F28 | Privacy | Self-service archive export |
| F29 | Safety | Appeal status tracker |
| F30 | Safety | Trusted community reviewers |
| F31 | Safety | Automated duplicate audio detection |
| F32 | Safety | Personal topic muting |
| F33 | Safety | Bystander redaction assistance |
| F34 | Reliability | Resumable uploads |
| F35 | Reliability | Opt-in offline publish queue |
| F36 | Reliability | Low-data mode |
| F37 | Reliability | Cross-device draft sync |
| F38 | Reliability | Adaptive streaming |
| F39 | Reliability | iOS client |
| F40 | Reliability | Downloadable accessibility language packs |

Premium access, creator tools and sponsored audio trails are possible business models only. No MVP payments, sponsorships or advertising. Mandatory safeguards for a public service are [launch conditions](ROADMAP.md), independent of this backlog.
