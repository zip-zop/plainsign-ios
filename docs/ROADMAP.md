# Roadmap
1. Validate camera capture, scan-to-sign, file protection and ingestion on physical devices; handle oversized PDFs, encrypted PDFs, deletion and orphan recovery, including interrupted scans.
2. Editor: one handwritten signature can be placed in PDF page coordinates, moved and resized, including rotated and cropped pages. Add undo and multiple placements.
3. Signature library: handwritten, typed, initials and date; protected storage, explicit reuse and deletion.
4. Export: explicit confirmation and sharing of a new PDF with an editable visual ink annotation are implemented. Add an optional flattened export and signing-event persistence; investigate integrity checks against a trusted reference.
5. Incoming share extension: app group inbox, coordinated file handoff, validate imports. Test extension lifecycle.
6. StoreKit 2: local entitlement cache, purchase/restore; core signing remains usable offline. Optional accounts deferred until purpose and privacy model are defined.
