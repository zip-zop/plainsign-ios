# PlainSign roadmap

**Reviewed:** 2026-12-21
**Scope:** iPhone-first, local PDF self-signing. This is a priority order, not a delivery-date commitment.

## Product direction

PlainSign should make one job clear: open or scan a PDF, add a visible signature, create a separate copy, and share it. Keep the core flow offline, account-free, and honest about what the signature proves. Do not expand into a general PDF suite or remote-signing service without new evidence and explicit product approval.

The selected editor direction is a compact **Fill & Sign** toolbar above the PDF, with a direct Signature action. Keep the current library’s separate import and scan entry points. This is the chosen design direction, not yet a usability finding.

The competitive opening is a **hypothesis**, not a proven advantage over Apple Preview: PlainSign may be easier to understand for people who want a focused signing flow and a clearly preserved original. On-device processing alone is not a unique differentiator. Validate the task against Preview, which is bundled on current iOS, as well as a small set of relevant PDF and self-sign apps.

## Current state

Implemented in the app:

- Local PDF library, Files import, and a multi-page camera-scan conversion flow.
- Draw one handwritten signature, place it on a page, move and resize it.
- Optional approximate signature-area suggestions with user-selectable color.
- Explicit confirmation and sharing of a new PDF; the stored original is not overwritten.
- Export as an editable visual ink annotation, not a certificate-based digital signature or identity proof.
- Simulator tests for core signing, scan conversion, coordinate geometry, export integrity, and cancellation.
- The selected contextual editor toolbar is implemented in the current working tree.

Still unverified or incomplete:

- Camera capture and the complete scan-to-share journey on supported physical hardware. A prior device run was blocked by a developer-disk-image compatibility error; recheck with the current Xcode/device combination.
- Resource bounds for unusually large or hostile PDFs, document deletion, startup reconciliation of file/database orphans, and recovery of temporary files after an interrupted process.
- Persistence-failure coverage for the document file/SwiftData boundary, and a release audit of file protection, backups, privacy-manifest requirements, and logs.
- Usability and accessibility of the complete flow with people unfamiliar with PlainSign.

## Priorities

### 1. Make the current flow dependable

Before adding more signing features:

- Verify import → sign → share, scan → sign → share, cancellation, and failure messages on supported physical devices. Confirm that originals remain unchanged.
- Set and enforce defensible PDF import limits for file size, page count, and page/render dimensions. Handle encrypted, malformed, provider-backed, and cancelled imports without blocking the UI or exhausting memory.
- Add user-visible document deletion and a reconciliation strategy for missing records/files and stale temporary artifacts. Report cleanup failures rather than hiding them.
- Add deterministic tests for persistence failures and recovery. Keep the existing coordinate-transform, export-integrity, and cancellation tests.
- Audit file protection, device-backup behavior, required-reason APIs/privacy manifests, and diagnostics before external distribution.
- Walk the chosen UI with VoiceOver and larger text; fix any issues that obstruct opening, signing, placement, or sharing.

**Exit check:** supported-device end-to-end flows work, failure paths are explicit, originals are preserved, and induced storage failures leave a recoverable state. Do not set a numerical success-rate target until a representative test corpus and baseline exist.

### 2. Validate the product and chosen interaction

The ten-app market review is a strategically selected comparison set, not a verified top-ten ranking. The interface review examined vendor-selected App Store screenshots, not installed apps or complete live workflows. Those sources show patterns—such as contextual Signature tools in PDF Expert/Foxit and page-focused controls in other PDF editors—but cannot establish actual tap counts, speed, accessibility, or user preference.

Next, run small, consented task studies using fictional documents. Compare the same job in PlainSign and Apple Preview; include Acrobat, PDF Expert, or Signeasy where available. Observe whether people can import, find Signature, place it accurately, understand the suggestion highlights, and share the right copy. Record confusion and errors as well as completion. Treat a small study as directional, not representative market proof.

Use what people struggle with to rank the next features. Do not redesign the selected toolbar or library based only on screenshots, and do not claim PlainSign is faster until tested.

### 3. Complete common forms, in the order evidence supports

Likely candidates, not an automatic feature commitment:

1. Multiple placements in one document, with undo/remove.
2. The smallest missing field set users need most—likely initials, date, and printed name/text.
3. Optional saved signatures or initials only if people value reuse; require explicit opt-in, protected storage, and obvious deletion.
4. A simpler “Open in PlainSign”/incoming share path if observed import friction justifies the extension’s implementation and lifecycle cost.

Keep field placement user-controlled. Do not turn approximate signature-area suggestions into claims that PlainSign detects every required field. Reassess the order after the task studies rather than building the entire list at once.

### 4. Defer monetization and broader export choices until value is demonstrated

- Keep the basic import, sign, and share task free while evaluating the product. StoreKit, a one-time price, and subscription pricing are not decisions yet; the prior proposed price ranges and conversion targets were hypotheses, not research findings.
- Consider flattened export only if users or compatibility testing show that editable ink annotations are a real problem. Explain that flattening changes editability but does not make a signature identity-verified or certificate-based.
- Persist signing events only if a validated user need warrants retaining that sensitive metadata. Local hashes and timestamps are not trusted evidence or proof of identity.
- Rename and search can follow once library size and user feedback show they are needed.

## Explicitly out of scope for now

Accounts, cloud document storage/sync, remote signer routing, enterprise audit claims, AI document analysis, broad PDF conversion/editing, and identity or legal-validity guarantees. Any network service, analytics, or third-party runtime dependency requires separate approval and a privacy review.

## Evidence and assumptions

- Repository, implementation status, and current risks: [assessment README](../research/plainsign-assessment-2026-12-19/README.md) and [repository assessment](../research/plainsign-assessment-2026-12-19/01-repository-assessment.md).
- Competitor positioning and selection limits: [market landscape](../research/plainsign-assessment-2026-12-19/02-market-landscape.md) and [research method and sources](../research/plainsign-assessment-2026-12-19/04-method-and-sources.md).
- App Store screenshots are promotional, vendor-selected static evidence; they do not prove current runtime behavior. The competitor set is not a download, revenue, or usage ranking.
- No pricing, retention, time-to-task, preference, or comparative-performance claim is validated by the research to date.
