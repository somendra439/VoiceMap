# Roadmap and quality gates

**In Development.** See the [current evidence](RELEASE.md) and [original journey IDs](PRD.md). The historical milestones below describe targets. They are not completion claims.

## Carry forward from Phase 00

Historical host findings follow. See [current security scope](../SECURITY.md).

- Flutter Doctor cannot parse the SDK Manager license result. The user handles any terms. Recheck before Android work. A successful sample build cannot settle license status.
- Both API 36 emulator cold launches timed out before rendering. The sample eventually responded. Repeat on an idle emulator and physical Android phone, capture time to visible UI and distinguish timeout from eventual success.
- Firebase CLI 16.0.1 audit found three moderate entries involving firebase-tools, glob and minimatch. Re-audit a pinned isolated installation and resolve or document risk before credentials. Only local Auth emulator configuration responded successfully. Other services and rules remain unverified.

## Original delivery targets

| Phase | Scope and prerequisites | Exit evidence required |
|---|---|---|
| 01 · Plan | Review scope, technical risks and test ownership. | 20 MVP and 40 future entries, each MVP mapped to a journey, seven linked documents. |
| 02 · Listen offline | After implementation approval, create the independent Flutter project. Use a bundled area, two synthetic clips, selectable pins, equivalent list, preview and one player. No remote SDK initialization. | J01–J03 pass with network disabled, including filter, empty state, injected load failure, retry and reset. Verify one selection through audible playback on hardware, TalkBack labels and zero provider requests. |
| 03 · Record locally | Add permission handling, preview, local owner, simulated publish, report and deletion. Requires a microphone-capable phone. | J05, local portions of J06, J08 and J09 pass. Test 59, 60 and 61 second inputs, denial, interruption, discard and restart. No residual audio after reset. |
| 04 · Emulator backend | Resolve CLI gate. Use demo project IDs, loopback Auth, Firestore, Storage and Functions with synthetic provider responses. | J04, J06, J08 and J09 pass against emulators. Test owner, other UID and signed-out reads and writes, malformed media, duplicate finalize, cleanup failure and late results. Zero unauthorized successes. |
| 05 · AI and map adapters | Complete J07 with labeled fixtures first. Review D2–D4, model substitutions, retention, tokens and spend. Live tests require separate approvals for accounts, configuration, resources and paid use. | Demonstrate J02, J06 and J07 with timeout and unsafe-output cases. Verify request counts and cost estimates. Track each live integration independently as blocked until measured. |
| 06 · Validation | Rerun all nine journeys in applicable modes. Conduct the PRD usability and performance trials. | Record actual results against every budget. Require resolution of safety defects, clean-clone offline demo verification and all public gates before any release request. |

For every revision record commit or working-tree identifier, device, mode, command, expected and observed behavior, exit status, test counts and redacted evidence. Mark Pass, Fail, Blocked or Not run. Run format, analysis, Flutter tests and debug APK build sequentially. Verify installation, visible launch and real interaction separately. Include poor connectivity, stale requests, permission revocation, large text and audio interruption. Never count a fixture as a live pass.

## Production access remains blocked

1. Establish community terms, age policy, bystander consent, data disclosures, reviewer staffing, escalation, appeal and removal procedures. Validate enforcement with synthetic abuse reports. [Google Play user-generated content guidance](https://support.google.com/googleplay/android-developer/answer/9876937)
2. Add user reporting and persistent blocking from a post without exposing an author ID. Enforce blocks on discovery, details and media. Recheck direct access after blocking. Test rate limits, account churn, attestation and spend cutoffs. A content report alone is insufficient.
3. Decide how anonymous owners can recover or prove control after reinstall. Provide account and associated data deletion, including an accessible external request route where required. Verify purge, backups, exceptions and notices against [Google Play user data policy](https://support.google.com/googleplay/android-developer/answer/10144311). Obtain privacy review before real user collection.
4. Confirm moderation coverage, vendor retention, map disclosure, actual costs and permissions. Review secret scans, dependency advisories, rules and IAM. Require a tested way to suspend uploads and paid processing.

## Portfolio publication is separate

Require all six on the same revision before requesting publication approval.

- Working source with verified core behavior.
- Professional README covering problem, solution, features and stack.
- Genuine application screenshots or video identifying simulated data.
- Architecture diagram reconciled with actual code.
- Independently reproducible setup and a safe `.env.example`.
- Honest project status. Keep **In Development** until evidence warrants a change.

Passing checks grants no permission to publish, deploy or enable billing.

## VoiceMap V2 · planned only

- Custom application icon, refined brand identity, animated splash screen, welcome and onboarding.
- Mobile number authentication, OTP verification and provider-supported anti-bot verification.
- Premium map-based home screen, voice-to-voice replies and an improved publishing workflow.
- Account management, privacy settings and application settings.
- Selective glass effects, motion design, haptic feedback, accessibility and performance improvements.

These are future design and engineering goals. V1 includes only local demo controls and emulator authentication. Live provider use and production distribution require separate review.
