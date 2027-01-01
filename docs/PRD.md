# Product requirements · In Development

**Hypothesis.** A visitor who currently scans reviews or asks a local group could hear a useful firsthand observation faster by opening an area and playing a short clip. A resident who hesitates to post under a public name could share a tip after hearing it back and checking the area shown. These are assumptions to test with adults using synthetic locations. No interviews or usability results are claimed.

**First success target.** In a moderated trial, at least four of five first-time testers should find and play a relevant sample within 30 seconds without help or location permission. Before submitting, all five should be able to explain what location others see and why their voice may identify them. Revise the flow if either check fails.

## Screen behavior

Explore Map opens first. Keep Explore, Record Voice and My Voices as stable destinations. Open Voice Details from a preview or owned item. Back restores the same area and filter. My Voices houses privacy, settings and demo reset. Keep the reporting action available on details without playing audio.

Start with dark charcoal surfaces and restrained mint for selection and primary actions. Use text and icons for status, a labeled list equivalent to pins, large text, TalkBack controls and touch targets of at least 48 dp. Test 4.5:1 normal text contrast. Favor one prominent action per screen. Avoid decorative motion, dense dashboard panels and heavy gradients.

## Acceptance map

Each row is a proposed functional test. M IDs refer to [the catalogue](FEATURES.md). Run applicable cases in the labeled demo and again against authorized live adapters. Local success cannot establish remote behavior.

| Test and scope | Starting condition and action | Visible result and stored effect | Failure and recovery |
|---|---|---|---|
| J01 · M19 | Fresh install offline. Choose Standalone Demo, change state, reopen and reset. | Every screen says “Demo · simulated data”. Bundled area and sample voices load. Local changes survive restart until reset restores the seed. Zero provider calls. | Corrupt local state offers confirmed reset. Never enter live mode automatically. |
| J02 · M01 M02 M03 M04 M05 M16 M20 | From Explore deny location, select a sample area, pan, zoom, filter by Tips and open a card. | Matching pins and list agree on area, category and duration. Clear restores results. Only the final area request updates the screen. No audio fetched or location history saved. | Show progress during fetch, “No voices here” with clear or move actions for zero results, and Retry for failure. Ignore stale responses. |
| J03 · M09 M10 | With a card selected open details, play, pause, seek halfway, resume and navigate back. | One stream plays. Elapsed and total update accessibly. Pause freezes progress. Back stops playback and restores Explore. No listening history. | A call or headphone disconnect pauses. Require manual resume. A failed load offers retry without losing selection. |
| J04 · M15 | In approved live mode start without a session, then relaunch. | Anonymous sign-in creates one private UID and reuses it on restart. My Voices shows only its posts. No public handle or UID. | On sign-in failure offer retry or explicit demo. Warn that clearing app data can lose ownership access. Never transfer posts to a new UID. |
| J05 · M06 M07 M08 M16 | With an area chosen tap Record, grant microphone, speak to the limit, preview, discard, then record again. | Timer stops at 60 seconds or earlier on Stop. Replay is local. Discard clears temporary audio. Show the exact public area label and identification warning before upload. | Denial leaves browsing available. Interruption stops capture and offers review or discard. Ambiguous area requires explicit selection. No background capture. |
| J06 · M07 M08 M11 M12 M20 | Signed in with a preview, select a category, accept terms and processing notice, then confirm once. | My Voices shows pending while upload and review run. One approved item appears in Explore with a machine transcript and up to three allowed tags. Category remains the author's choice. | Reject overlong media. Reuse the submission ID after network loss. Partial or unavailable transcript stays labeled and held for review. Never publish on a failed safety check. |
| J07 · M13 M14 | On an approved transcript tap Ask AI, then separately tap Hear answer. Repeat both. | Show a short labeled AI reply grounded in the clip. Speech uses that reply. Reuse valid results. No generated speech before the second action. | Timeout offers status or retry. Unsafe output stays hidden. Failed speech leaves text and original playback usable. |
| J08 · M17 | From another person's details choose Report, select harassment, privacy, spam or other, and submit twice. | One private receipt, item hidden for reporter, one review entry. Report alone never confirms wrongdoing. | If offline show “Not sent” and keep selection for manual retry. Never display a false receipt. |
| J09 · M18 | Owner opens My Voices, cancels deletion once, then confirms and reopens. | Cancel changes nothing. Confirm hides the item from new reads and playback. Track cleanup separately until assets and derivatives are removed. | Reject another UID. An offline attempt stays unconfirmed. Recheck status after timeout. A late AI result cannot restore the post. |

## Safety before exposure

Explain audience, approximate placement, third-party processing, bystander consent and deletion limits before submission. Ask users to avoid names, addresses and unconsenting voices. An area label describes the chosen place and carries no proof of presence. Allow browsing without GPS. No public author links, replies, direct messages, monetization or background tracking in MVP.

For a controlled pilot, hold uploads privately for media validation and transcript screening. A designated reviewer must approve publication or reject with a reason. Treat audio as sensitive even when the transcript seems harmless. Prioritize credible threats and exposed personal information for immediate restriction and escalation. Triage ordinary reports within a proposed 24 hours. A reviewer checks minimum necessary evidence, records reason and outcome, removes or restores access and offers an appeal contact. Restrict reviewer access and audit actions. No staffed operation exists. See [public launch gates](ROADMAP.md).

## Proposed budgets

Measure on a named Android device, record build mode and network profile, and report failures alongside timings. These are targets, not observed performance.

- Across 20 profile-mode starts on a physical test phone, target p95 under 3 seconds to interactive demo list and under 500 ms from Play to audible bundled audio. Check TalkBack, large text and loss of connectivity separately.
- During a scripted 10-second pan with no 350 ms pause, allow one final request, at most 30 results and zero media downloads. Measure requests and bytes. Cap a recorded upload at 1 MiB.
- Demo provider spend must be zero. Per approved clip target one transcription, one tagging pass and at most one cached reply and one speech render per version. Cap replies at 100 output tokens and speech input at 400 characters. Reject oversize outputs before synthesis.
- Before any paid pilot, price 100 one-minute submissions with 20 replies and 10 speech requests at current rates. Include retries, moderation, reads, downloads and map users separately. Proposed AI ceiling US$5 per such batch. If projected spend exceeds it, disable paid actions pending review. No budget is authorized.
