# Repository assessment

## Executive judgment

PlainSign is a coherent early vertical slice with a unusually sensible security posture for its age. It has a real end-to-end story—import or scan, open, draw, place, resize, confirm, and share a new PDF—rather than a set of disconnected screens. Its architecture is appropriately small and native.

It is not release-ready yet. The largest risks are not visual polish or a lack of AI. They are document lifecycle completeness, unbounded work on the main actor, behavior on hostile or unusually large PDFs, incomplete recovery paths, and a feature proposition that is currently too close to Apple's free built-in Preview experience.

## What exists now

The snapshot implements:

- A SwiftUI/SwiftData document library.
- Security-scoped PDF import and VisionKit camera scanning.
- Local PDF storage under Application Support with complete file protection on written files.
- SHA-256 of original bytes stored as local integrity metadata.
- PDF preview using PDFKit.
- PencilKit signature capture normalized into strokes.
- A single page-coordinate signature placement with drag and size adjustment.
- Rotation- and crop-box-aware signature geometry.
- Export to a separate temporary PDF with an editable ink annotation.
- Explicit confirmation that the result is a visual signature rather than a certificate-based digital signature.
- Cancellation checks, protected temporary files, share-sheet cleanup, and error reporting.
- Tests covering known hashes, coordinate geometry, page rotation, visible export content, temporary-file failures, appearance, layout, and cancellation.

Not yet implemented:

- Document deletion, rename, search, or orphan recovery.
- Typed signatures, initials, date, text, or checkboxes.
- Multiple placements or undo.
- A protected reusable-signature library.
- Flattened export.
- Persistence of `SigningEvent`.
- Incoming share extension.
- StoreKit entitlement handling.
- Account/cloud/remote-signing workflows (intentionally absent).

## Architecture assessment

### Strong choices

1. **Native, small dependency surface.** SwiftUI, SwiftData, PDFKit, VisionKit, PencilKit, CryptoKit, and UIKit are enough for this scope. There is no third-party runtime supply-chain or tracking surface.

2. **Feature-oriented organization.** The split between Library, Scanner, Editor, Signatures, Core, and Services is appropriate at this size. It avoids premature layers while keeping export and storage responsibilities explicit.

3. **Original immutability is real in the current flow.** Export reconstructs a `PDFDocument` from the saved original bytes and writes a separate temporary result. Preview annotations are added to the in-memory preview document and are not written back to the original URL.

4. **Coordinates are modeled in page space.** `SignaturePlacement` stores a page index, center, and orientation vectors. This is the correct foundation for rotated and cropped PDFs and is materially better than storing screen coordinates.

5. **Security language is disciplined.** `SigningEvent` and `docs/SECURITY.md` correctly state that local hashes and device timestamps are not identity proof, nonrepudiation, or trusted timestamps.

6. **Export has meaningful checks.** The exporter reopens the output, verifies page count, annotation count, path count, and expected bounds. The test renders pages and checks that visible ink increased while prior content and annotations remain.

### Boundaries that should remain explicit

- `DocumentStore` should become an injected actor/service boundary rather than a static namespace once deletion, migrations, failure injection, and recovery are added.
- PDF processing needs an explicit execution policy. The UI is correctly MainActor-oriented, but PDFKit/UIKit work is currently sent through detached tasks without a documented or tested thread-safety boundary.
- The editor state will soon outgrow several independent `@State` properties. An `@Observable @MainActor` editor model would make cancellation, recovery, dirty state, and multi-placement undo easier to reason about.
- SwiftData records and PDF files form one logical aggregate but are committed separately. That cross-store transaction needs a reconciliation strategy, not only best-effort rollback.

## Risk register

### P0 — address before external beta

#### 1. Unbounded import work can block or exhaust the UI process

`LibraryView` reads an entire security-scoped URL with `Data(contentsOf:)` from the file-import completion path, and `DocumentStore.save` parses and hashes the full PDF synchronously on MainActor. There is no file-size, page-count, decompression, or render budget. A large or malicious PDF can cause a long UI stall or memory pressure.

Recommended acceptance criteria:

- Stat the file before reading and enforce a documented initial size limit.
- Coordinate reads from external providers and handle iCloud/download failures.
- Perform bounded read/validation/hashing off the UI actor behind a Sendable service boundary.
- Reject or warn on page-count and rendered-dimension limits.
- Test oversized input, cancellation during import, encrypted PDFs, zero-page PDFs, and provider failures.

#### 2. Camera scanning is high-cost MainActor work and creates uncontrolled page geometry

The VisionKit delegate renders all captured pages into one in-memory PDF during a UI callback. Each page uses the scan image's raw dimensions as PDF points, which can produce huge physical page boxes and very large output. There is no cancellation or memory budget.

Recommended acceptance criteria:

- Normalize each page to a documented paper-size or maximum dimension while preserving aspect ratio.
- Move safe rendering work off MainActor after copying the required images.
- Introduce page-count and pixel budgets with a clear user error.
- Test multi-page scans on older supported hardware, not only a simulator.

#### 3. The document lifecycle is incomplete

Users cannot delete documents. A SwiftData save failure triggers best-effort file deletion with `try?`, so a cleanup failure is hidden and can leave an orphan. Missing files produce a generic open failure, and there is no startup reconciliation. Temporary exports are normally removed after sharing, but an app crash or termination can leave protected temporary directories indefinitely.

Recommended acceptance criteria:

- Add user-visible delete with explicit file/record error handling.
- Reconcile records, stored PDFs, and stale temporary exports at startup.
- Define recoverable states for “record exists, file missing” and “file exists, record missing.”
- Never hide cleanup failure; persist or surface a repair-needed state.
- Add deterministic failure injection tests for every file/SwiftData boundary.

#### 4. Required persistence-failure coverage is missing

The test suite covers temporary-export failure but not the main document-ingestion transaction. The repository conventions explicitly require persistence-failure tests.

Add tests for:

- File write fails before record insertion.
- SwiftData save fails after file write and cleanup succeeds.
- SwiftData save fails and cleanup also fails.
- A stored PDF disappears or becomes unreadable.
- Deletion succeeds on one side and fails on the other.
- Startup reconciliation is cancelled.

#### 5. App Store privacy-manifest readiness has not been established

No `PrivacyInfo.xcprivacy` was visible. The app uses `@AppStorage`/UserDefaults and file APIs that need to be audited against Apple's required-reason API list. Since May 2024, App Store submissions using covered APIs without approved reasons are rejected. Add only accurate reasons and generate an archive privacy report before release; do not guess reasons. See [Apple's required-reason guidance](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api).

#### 6. Build and physical-device status is unverified in this snapshot

The generated project is ignored and concurrent implementation work was active. No XcodeGen or build command was run for this report. Before merging or describing the signing flow as working, run the required sequence in a clean state and test scanning, Pencil input, share-sheet cancellation, backgrounding, low storage, and file protection on physical devices.

### P1 — address before a 1.0 claim

#### 7. The current output is intentionally editable

The signature is a PDF ink annotation and can be moved or removed in a capable editor. That is acceptable if clearly labeled, but many users expect the returned copy to look fixed. Offer two explicit modes:

- **Editable annotation:** preserves document structure and future editing.
- **Flattened visual copy:** renders the mark into page content, with a warning that flattening still does not prove identity.

Keep the current wording that neither mode is a certificate-based digital signature.

#### 8. Original integrity metadata is stored but not used

`DocumentRecord.originalHash` is calculated but not checked when opening a document. `SigningEvent` exists but is not persisted. Either make the digest useful—detect local corruption relative to the stored reference—or remove it from the user proposition. Never market it as proof of signer identity.

#### 9. Essential “return this form” fields are absent

A large share of real signing jobs also needs a date, printed name, initials, text, or a checkbox. Without these, users will still leave PlainSign for Preview, Acrobat, or Signeasy. This is higher priority than OCR, AI summaries, conversion, or team workflows.

#### 10. There is no fast ingress path

The user must launch PlainSign and import manually. An incoming share extension or “Open in PlainSign” flow is central to the promised speed: email/message attachment → PlainSign → sign → return.

#### 11. Accessibility and layout need broader validation

The library has useful labels, minimum target sizes, dark mode, and a Dynamic Type test. However, custom fonts are multiplied by both width scaling and `@ScaledMetric`, which can produce unusually large typography on wider devices. The signature canvas is labeled but drawing itself is not accessible to users who cannot use touch drawing; typed signature creation is the practical alternative. Add VoiceOver journey tests and iPad split-view coverage.

### P2 — improve after the core loop is dependable

- Rename and search.
- Multiple signature/initial/date placements with undo/redo.
- Explicitly protected reusable signatures with opt-in saving and deletion.
- File-provider locations and an optional “do not retain imported copy” mode.
- A local export receipt that states source hash, output hash, app version, export mode, and local time while clearly disclaiming identity/trusted-time claims.
- iPad and Mac Catalyst only if the same focused interaction remains excellent.

## Product-quality scorecard

Scores describe this snapshot, not the team or future potential.

| Area | Score | Reason |
|---|---:|---|
| Product focus | 4/5 | Clear offline signing loop and honest scope. |
| Architecture | 3.5/5 | Good native boundaries; static storage and execution policy will strain next. |
| Original preservation | 4/5 | Separate export and meaningful tests; lifecycle still incomplete. |
| Security posture | 4/5 | Excellent claims discipline; backup/privacy-manifest and recovery work remain. |
| Reliability | 2.5/5 | Strong export checks, but import/scan limits and cross-store recovery are missing. |
| Test strategy | 3/5 | Coordinate/export/cancellation tests are unusually good; persistence/device/hostile-input gaps are material. |
| Accessibility | 2.5/5 | A good start, not yet a complete signing journey. |
| Release readiness | 2/5 | Vertical slice, not yet an external 1.0. |

## Suggested verification matrix

| Dimension | Minimum cases |
|---|---|
| PDF geometry | 0/90/180/270 rotation; non-zero crop origin; media/crop mismatch; landscape; mixed page sizes |
| PDF security | encrypted; locked; annotation-disallowed; malformed xref; zero page; very large page |
| Scale | 1, 20, 100+ pages; size limit boundary; high-resolution scan; low-memory device |
| Storage | low disk; protection while device locked; missing file; orphan file; SwiftData failure; cleanup failure |
| Export | editable and flattened; existing annotations/forms; text/vector preservation; cancellation at each phase |
| Lifecycle | background/foreground; terminate during export; stale temp cleanup; share cancel and share failure |
| UI | smallest iPhone; iPad split view; portrait/landscape; VoiceOver; largest Dynamic Type; light/dark |

## What not to build yet

- A cloud signing backend.
- Accounts or contact graphs.
- Remote multi-party signature routing.
- AI document summaries.
- A broad PDF conversion suite.
- Claims of legal identity, notarization, tamper-proofing, or nonrepudiation.

Those would expand cost, privacy exposure, and support burden before the narrow local workflow has earned retention.
