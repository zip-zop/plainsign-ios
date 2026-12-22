# PlainSign
Native iOS 18+ offline document signing utility. Swift 6, SwiftUI, SwiftData, PDFKit, VisionKit, PencilKit. No third-party runtime dependencies.

## Setup
On macOS with Xcode 16 or newer:

```sh
brew install xcodegen
xcodegen generate
open PlainSign.xcodeproj
```
Select an iPhone simulator; scanning requires a supported physical device. Set your own bundle identifier and signing team for device builds.

The app follows the device's appearance until you use the library's moon/sun button to choose light or dark mode. Your choice is remembered.

The bundle identifier changed from `com.example.inkstone` to `com.example.plainsign` with the rename. Existing Inkstone installations and their local documents remain separate; documents are not migrated automatically.

## Status
Import a PDF, draw one signature, tap a page to place it, drag or resize it, and share a new signed copy. The original remains unchanged. The mark is an editable visual PDF annotation, not a certificate-based digital signature or proof of identity. PDFs that prohibit annotations cannot be signed. Temporary share files are protected and removed when sharing ends; if cleanup fails, the app reports an error.

On a supported physical iPhone or iPad, the Scan button opens the camera scanner. Captured pages are converted into a new PDF and saved in the library, where they can be opened and signed. Conversion processes pages one at a time, caps each image at 3,000 pixels on its longest side, and uses JPEG compression; it is not a lossless capture. The simulator cannot capture camera scans. Temporary scan files are protected and normally removed after saving, cancellation, or error. An interrupted app termination can leave temporary or partial files; automatic recovery remains planned.

After drawing a signature, PlainSign highlights possible signature areas. Use the highlighter button to turn suggestions off or choose a color. Detection uses signature fields and English labels near lines, with on-device text recognition for image-only pages. It is approximate: suggestions can be missed or incorrect, and you can still place a signature anywhere. Highlights are not included in the exported PDF.

The signing and scan-conversion flows have simulator coverage; camera capture, file protection, and the complete scan workflow still need physical-device testing. Additional fields, reusable signatures, flattened export, and a share extension are candidates for user validation, not committed scope. Signing-event persistence and StoreKit are deferred pending a demonstrated need. No account or network service exists.

See docs/ROADMAP.md and docs/SECURITY.md. XcodeGen is a development-only dependency. The generated Xcode project is intentionally not committed.
