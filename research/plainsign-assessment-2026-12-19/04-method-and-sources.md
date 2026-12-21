# Method and source ledger

## Research method

### Repository review

The review covered every visible app/test/documentation file, `project.yml`, `.gitignore`, CI configuration, Git history/status, and the concurrent uncommitted signing work. It was static analysis only. No source mutation, generation, build, simulator, or device test was performed.

The review evaluated:

- Product completeness and workflow coherence.
- Swift/SwiftUI architecture and actor boundaries.
- Original-PDF preservation and page-coordinate placement.
- Persistence, cleanup, cancellation, and failure paths.
- Threat-model alignment and claims discipline.
- Test coverage against repository conventions.
- Competitive viability as of the research date.

### Market selection

The ten-product set was selected by direct task substitutability, US App Store footprint, current maintenance, and strategic relevance. App Store ratings and counts are useful signals of installed goodwill but are not active-user, revenue, or market-share measures.

Vendor reach claims are reported as claims. They were used to understand positioning and scale narratives, not to calculate market share. Prices vary by territory, promotion, legacy plan, and storefront; the analysis focuses on pricing architecture rather than a brittle price sheet.

### Limitations

- No paid market-intelligence dataset was used.
- No competitor app was installed or instrumented during this pass.
- App Store reviews are anecdotal and subject to selection bias.
- Company claims and Apple privacy labels are developer-supplied unless Apple says otherwise.
- Legal observations are product-positioning boundaries, not legal advice.
- The repository was changing concurrently, so findings should be rechecked after the Copilot work is merged or discarded.

## Primary competitor sources

Accessed 2026-12-19, US storefront unless noted.

1. Apple Support, [Get started with Preview on iPhone](https://support.apple.com/en-gb/guide/iphone/iph7239ea3b5/ios) — bundled Preview capabilities including forms, signatures, scanning, and PDF changes.
2. Apple Support, [Annotate a PDF or image in Preview on iPhone](https://support.apple.com/en-euro/guide/iphone/iph73ca5c8e6/ios) — signature, text, and annotation workflow.
3. Apple, [iOS 26 feature summary](https://www.apple.com/ca/os/pdf/All_New_Features_iOS_26_Sept_2025.pdf) — Preview launch, scanning, signing, editing, and export.
4. Apple App Store, [DocuSign](https://apps.apple.com/us/app/docusign-upload-sign-docs/id474990205) — ratings, free signing, formats, subscriptions, workflow, and privacy disclosure.
5. Apple App Store, [Adobe Acrobat Reader](https://apps.apple.com/us/app/acrobat-reader-pdf-editor/id469337564) — ratings, installs claim, free fill/sign, premium suite, and product positioning.
6. Apple App Store, [PDF Expert](https://apps.apple.com/us/app/pdf-expert-editor-reader/id743974925) — ratings, Editors’ Choice, fill/sign, Apple-device strategy, and premium features.
7. Apple App Store, [iLovePDF](https://apps.apple.com/us/app/ilovepdf-pdf-editor-scan/id1207332399) — ratings, languages, scan/sign, PDF toolkit, and cloud-drive connections.
8. Apple App Store, [Signeasy](https://apps.apple.com/us/app/signeasy-sign-pdf-documents/id381786507) — ratings, Editors’ Choice, offline support, languages, workflow, scale claims, prices, accessibility, and reviews.
9. Apple App Store, [signNow](https://apps.apple.com/us/app/signnow-e-signature-app/id489262811) — ratings, user claim, offline sync, routing, audit history, prices, and privacy disclosure.
10. Apple App Store, [Smallpdf](https://apps.apple.com/us/app/smallpdf-scanner-pdf-editor/id1485259500) — ratings, reach claim, task bundle, subscriptions, and languages.
11. Apple App Store, [Foxit PDF Editor](https://apps.apple.com/us/app/foxit-pdf-editor/id507040546) — ratings, digital certificates, enterprise controls, prices, and privacy disclosure.
12. Apple App Store, [Xodo](https://apps.apple.com/us/app/pdf-reader-editor-xodo/id805075929) — ratings, saved signatures, flattening, Apple Pencil, storage integrations, and reviews.
13. Apple App Store, [PandaDoc](https://apps.apple.com/us/app/pandadoc-create-send-docs/id1210645479) — reviewed as an adjacent agreement-workflow product; excluded from the final ten because its mobile footprint and direct self-sign substitutability were weaker than Xodo's.
14. Apple App Store, [Adobe Acrobat Sign](https://apps.apple.com/us/app/adobe-acrobat-sign/id481082197) — reviewed separately from Reader; excluded because the iOS companion has low current ratings and overlaps Adobe's broader Acrobat entry point.

## Category and strategy sources

1. FeaturedCustomers, [Fall 2025 Electronic Signature Customer Success Report](https://cdn.featuredcustomers.com/customer_success_report/FC-CUSTOMER-SUCCESS-REPORT-FALL-2025-ELECTRONIC-SIGNATURE.pdf) — cross-check of enterprise e-signature vendors. This is a secondary commercial report, not an objective market-share census.
2. G2, [E-signature software with mobile signatures](https://www.g2.com/categories/e-signature/f/mobile-signatures) — cross-check of category participants and common workflow benefits.
3. European Commission, [What is eSignature](https://ec.europa.eu/digital-building-blocks/sites/spaces/DIGITAL/pages/467109069/What%2Bis%2BeSignature?reload=true) — simple, advanced, and qualified signature distinctions.
4. Apple Developer, [Creating Your Product Page](https://developer.apple.com/app-store/product-page/) — message hierarchy, keywords, localization, and product page optimization.
5. Apple Developer, [Custom Product Pages](https://developer.apple.com/app-store/custom-product-pages/) — segmented pages, measurement, and Apple's reported average conversion effect.
6. Apple Developer, [Product Page Optimization](https://developer.apple.com/app-store/product-page-optimization/) — testing icons, screenshots, and previews.
7. Apple Developer, [Apple In-App Purchase design guidance](https://developer.apple.com/design/human-interface-guidelines/apple-in-app-purchase) — letting users experience value, clear terms, restoration, and subscription presentation.

## Release/privacy sources

1. Apple Developer, [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files) — manifest content and target integration.
2. Apple Developer, [Describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api) — required categories, approved reasons, and App Store enforcement.
3. Apple Developer, [TN3183: Adding required reason API entries](https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest) — implementation process and categories.

## Suggested next research

Desk research should now give way to direct evidence:

1. Install and complete the same five sample tasks in Preview, Acrobat, PDF Expert, Signeasy, and PlainSign; record taps, elapsed time, errors, account prompts, and output semantics.
2. Interview 8–12 people who signed a sensitive PDF in the last 90 days. Recruit a mix of occasional users, sole proprietors, and field workers.
3. Test willingness to pay for three offers: free-only, US$9.99 lifetime, and US$19.99 lifetime with reusable field presets.
4. Run output files through Preview, Acrobat, PDF Expert, and common browser viewers to validate annotation and flattened compatibility.
5. Have counsel review the final App Store language and in-app export explanation before any claims about electronic-signature validity.
