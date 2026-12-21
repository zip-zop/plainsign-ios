# PlainSign repository and market assessment

Point-in-time assessment prepared on 2026-12-19 (America/Los_Angeles).

This folder is intentionally separate from the product source. No application, test, project, or existing documentation file was changed for this assessment.

## Snapshot boundary

- Repository commit: `03306137541fd5359194d99dd8b1c3322bee80c5` (`Rename Inkstone to PlainSign`).
- The working tree contained concurrent, uncommitted Copilot work. The assessment includes the files visible at the snapshot time, including the signing/export implementation.
- The repository contained about 1,296 lines across app source, tests, and existing docs at the snapshot time.
- This was a read-only review of the product code. XcodeGen and `xcodebuild test` were deliberately not run because they generate files and the request prohibited changes outside this research folder. Nothing here is a build-success claim.
- App Store figures are a US-storefront snapshot and will change. Vendor reach figures are vendor claims, not independently audited market share.

## Contents

1. [Repository assessment](01-repository-assessment.md)
2. [Market landscape and ten-app benchmark](02-market-landscape.md)
3. [Recommended product and go-to-market strategy](03-product-strategy.md)
4. [Method and source ledger](04-method-and-sources.md)

## Bottom line

PlainSign should not try to become a smaller Adobe Acrobat or DocuSign. Basic PDF signing is now bundled into Apple Preview and is free in several enormous apps. The credible opening is narrower: the fastest, clearest, local-only way to sign and return a PDF on Apple devices, with no account, no document upload, honest security language, and a fair one-time upgrade.

The current code already supports that direction: it is native, has no third-party runtime dependencies, keeps originals unchanged, uses page-coordinate placements, and explicitly avoids identity claims. It is still an early vertical slice rather than a release-ready product. Import/scanning resource limits, document deletion and recovery, temporary-file recovery, persistence-failure coverage, privacy-manifest work, device validation, and essential form fields should come before growth features.
