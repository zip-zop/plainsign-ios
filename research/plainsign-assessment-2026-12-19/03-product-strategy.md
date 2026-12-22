# Recommended product and go-to-market strategy

> **Status:** This is a point-in-time strategy hypothesis from 2026-12-19, not an approved product plan. The current priorities and decisions are in [the product roadmap](../../docs/ROADMAP.md). Proposed pricing, time-to-task, preference, and conversion thresholds below have not been validated.

## Strategic choice

Position PlainSign as:

> The private, no-account way to sign and return a PDF on iPhone. Your documents stay on your device, your original stays unchanged, and you choose an editable or flattened copy.

This is a focused consumer/prosumer utility, not an agreement cloud and not a full PDF editor.

## Positioning structure

### Audience

Apple users who occasionally or repeatedly need to sign sensitive PDFs themselves and return them quickly.

### Problem

The built-in route is easy to overlook and not always confidence-inspiring; large PDF/e-signature apps add account, cloud, subscription, and tool complexity to a simple private task.

### Promise

From attachment to returned signed copy in under a minute, even offline.

### Reasons to believe

- Native Apple frameworks.
- No account, network service, third-party runtime SDK, ads, or analytics.
- Original file is never overwritten.
- Protected local and temporary storage.
- Explicit final confirmation.
- Transparent export mode and limitations.

### Deliberate exclusions

- No remote signature requests.
- No “verified identity” claim.
- No certificate/qualified signature claim.
- No cloud document vault.
- No AI reading of private documents.

Exclusions are part of the product, not an apology.

## Recommended product sequence

### Phase 0 — make the vertical slice trustworthy

Goal: a beta that can safely process ordinary and adverse documents.

1. Bound import and scan size, pages, and memory.
2. Move expensive safe work off MainActor through explicit services.
3. Add delete and startup reconciliation for records/files/stale temp exports.
4. Add persistence failure injection and tests.
5. Audit file protection, backup behavior, privacy manifest, logs, and archive privacy report.
6. Validate all rotation/crop cases and existing annotations/forms.
7. Run XcodeGen and the full test suite in CI and locally; complete a physical-device matrix.

Exit metric: at least 99% successful import-to-share completion on the supported test corpus, with no orphaned files after induced failures.

### Phase 1 — close the real task, not just the signature

Goal: complete the common “fill, sign, and send back” job.

1. Incoming share extension.
2. Multiple placements with undo/redo.
3. Initials, date, printed name, free text, and checkbox.
4. Optional saved signature/initials with explicit “save for reuse,” protection, and delete.
5. Editable and flattened output choices.
6. Rename/delete/search in the library.
7. A privacy/on-device explainer that appears at the right moment, not a long onboarding carousel.

Exit metric: median first-time attachment-to-share time under 60 seconds and repeat-use time under 30 seconds on a representative three-field form.

### Phase 2 — earn a paid upgrade

Goal: monetize repeat convenience without degrading the urgent free task.

Suggested free tier:

- Import/scan, draw one signature, place it, and share a new copy.
- No watermark.
- No account.
- Offline forever.

Suggested one-time Pro unlock:

- Saved signatures and initials.
- Multiple placements.
- Date/name/text/checkbox bundle.
- Flattened export.
- Reusable field presets.
- Batch signing or multi-document session if user research validates it.

Potential launch pricing to test, not assume: US$9.99–19.99 one-time. A lower introductory price can seed reviews. Avoid a subscription until the product provides clear recurring value; local PDF signing has negligible recurring service cost and competes with free built-in tools.

Keep restore purchases simple and preserve core offline signing as the repository roadmap promises.

### Phase 3 — deepen the niche

Only after retention evidence:

- “Do not retain source” session mode for highly sensitive one-off documents.
- Local workflow presets such as “signature + printed name + today.”
- Optional local export receipt with careful disclaimers.
- iPad-optimized placement and keyboard support.
- Mac app if customer behavior shows cross-device demand.

Do not use cloud synchronization for reusable signatures by default. If iCloud/CloudKit is ever considered, treat it as a new threat model and ask for explicit product approval.

## Competitive response to Apple Preview

Apple's bundled app makes a generic signing utility difficult to sustain. PlainSign needs a measurable advantage:

| Dimension | Preview | PlainSign target |
|---|---|---|
| Discovery | Already installed, but signing controls sit among general PDF tools | Signing is the entire interface |
| Privacy explanation | Benefits from Apple trust; processing details are implicit | Explicit local-only promise and honest backup statement |
| Original handling | General file editing behavior | Always preserve source and create a named copy |
| Repeated field bundle | General form filling | One-tap signature/initial/date/name presets |
| Export semantics | General markup/share | Explicit editable versus flattened choice |
| Older OS reach | Standalone Preview starts at iOS 26 | iOS 18+ while commercially worthwhile |
| Price | Free | Free core; pay once for repeated convenience |

If PlainSign cannot become faster and clearer than Preview for a three-field signed form, it does not yet have a product moat.

## Go-to-market plan

### 1. App Store message hierarchy

First sentence:

> Sign and return PDFs privately—no account, no upload, no subscription required for basic signing.

First five screenshot jobs:

1. “Open a PDF from Mail or Files.”
2. “Add signature, initials, and date.”
3. “Your document stays on this device.”
4. “Your original is never changed.”
5. “Share an editable or flattened copy.”

Avoid leading with “legally binding,” SHA-256, audit, or “military-grade” language.

### 2. Search intent

Target specific jobs rather than the broadest category terms:

- sign PDF offline
- sign PDF without account
- private PDF signer
- fill and sign PDF iPhone
- add signature and date to PDF
- scan sign send
- no subscription PDF signer

Apple recommends concise first-sentence differentiation, specific keywords, localization, and product-page testing. See [Creating Your Product Page](https://developer.apple.com/app-store/product-page/).

### 3. Custom product pages

Create distinct pages for:

- Privacy/no upload.
- Scan, sign, send in the field.
- Fill signature + initials + date.
- One-time purchase/no subscription.

Apple permits up to 70 custom product pages and reports that tailored pages improve conversion on average; use that as a testing capability, not a guaranteed outcome. Measure downloads, retention, and proceeds by page. See [Custom Product Pages](https://developer.apple.com/app-store/custom-product-pages/).

### 4. Content acquisition outside the app

Build a small website with useful, truthful task pages:

- How to sign a PDF privately on iPhone.
- Apple Preview vs a dedicated offline signer.
- Editable annotation vs flattened PDF.
- What an electronic signature image does and does not prove.
- How to sign a scanned document without uploading it.

Do not upload documents to a web tool; the site should explain and direct to the app. This borrows the task-based acquisition strength of Smallpdf/iLovePDF without changing PlainSign's local-only product.

### 5. Review and support loop

Ask for a rating only after a successful share, never during an urgent task. Offer a local “report a problem” route that lets the user choose whether to attach diagnostics; never attach document content or names automatically.

Track no in-app analytics initially. Use privacy-preserving signals available through App Store Connect—impressions, conversion, downloads, proceeds, crashes, and opt-in feedback. If product analytics are later proposed, require explicit approval and a new privacy review.

## Metrics

Without adding an analytics SDK, the team can still manage the business with:

### Acquisition

- App Store impression → product-page-view rate.
- Product-page-view → download conversion.
- Conversion by custom product page and territory.
- Keyword rank and organic/paid source mix.

### Quality

- Crash-free sessions and hangs from App Store/Xcode diagnostics.
- Export-related support contacts per 1,000 downloads.
- Test-corpus import/export pass rate.
- App review themes and rating distribution.

### Business

- Download → one-time Pro purchase conversion.
- Refund rate.
- Pro proceeds by acquisition page.
- Support time per paying user.

### User-value research

Because on-device analytics are intentionally absent, run small consented usability studies and ask users to screen-record non-sensitive sample documents. Measure:

- Time to find import/share entry.
- Time to complete signature + initials + date.
- Placement errors and undo use.
- Understanding of editable versus flattened.
- Confidence that documents were not uploaded.

## Decision gates

### Gate A: after hardened beta

Proceed if users can reliably complete the workflow and understand the output. Stop feature expansion if import/export failures or document-loss fears appear.

### Gate B: after parity fields and share extension

Proceed with paid launch if at least 40% of recruited target users prefer PlainSign to Preview for the representative task and the median time is materially lower.

### Gate C: after paid launch

Keep the focused one-time-purchase model if conversion and support economics are healthy. Do not add cloud/team features merely to create subscription revenue; that would move PlainSign into the incumbents' strongest territory.

## One-year strategic thesis

PlainSign can become a respected indie utility by being the anti-suite: small, native, private, honest, and excellent at a single stressful moment. The product is unlikely to win by feature count or enterprise compliance. It can win by making the user feel certain—certain where the document is, certain the original is intact, certain what the output means, and certain they will not be forced into an account or recurring payment to finish the job.
