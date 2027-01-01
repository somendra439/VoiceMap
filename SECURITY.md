# Security scope

This is a development build for synthetic data on a trusted Android device and a trusted workstation. No production service or support SLA exists. Report vulnerabilities privately to the maintainer through GitHub private vulnerability reporting if enabled. Otherwise request a private channel without publishing details. Send minimal synthetic reproduction steps, version and expected behavior. Never post credentials, logs with identifiers, location, recordings or personal transcripts.

## Boundaries

- Microphone capture requires a tap and permission. Draft files use app-private Android no-backup storage. Reset leaves them intact. Device access or compromise can expose audio. A voice or a coarse area can identify someone.
- Foreground location is optional. The app converts a fix to a cell center. The live map provider can receive viewport and network information when configured. A client token is extractable. Use a restricted public token only and review provider telemetry before enabling it.
- Firebase emulators use cleartext loopback and test identities. Local administrators can bypass Rules. Never expose ports to a LAN, use production credentials or treat anonymous accounts as identity verification. The API checks sessions, ownership, visibility, media and state independently of the UI. Storage denies direct access. Firestore restricts individual reads and denies client writes. Pending content is private. Trusted approval in tests is a fixture step.
- Consent precedes transcription. Reviewed text goes only to the configured local model on explicit request. Results cannot approve posts. Malicious text, poor recognition and invented interpretations remain possible. Only use trusted model files, device speech engines and local processes. Deleting a submission and deleting a local draft are separate actions. Do not publish emulator exports.
- Production needs abuse controls, rate limits, moderation operations, account recovery and deletion, secure transport, retention policy, provider review and independent testing.

## Dependency exposure

The locked Functions audit returned zero findings. The development CLI audit returned three moderate entries in firebase-tools, glob and minimatch. Pattern handling and traversal are relevant when operating on untrusted trees or patterns. The isolated runner uses fixed inputs and no cloud login. Keep it local, avoid untrusted projects and recheck before updating. See [audit details](VERIFICATION.md#security-and-dependency-review). No forced dependency changes. This review cannot certify transitive dependencies or runtime security.
