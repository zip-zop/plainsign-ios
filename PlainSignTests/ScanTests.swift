import PDFKit
import Testing
import UIKit
@testable import PlainSign

private enum TestScanError: Error { case expected }

#if targetEnvironment(simulator)
@Test @MainActor func simulatorDoesNotOfferCameraScanning() {
    #expect(!ScannerView.isSupported)
}
#endif

@MainActor
private func quadrantImage() throws -> CGImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let image = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 180), format: format).image { _ in
        UIColor.red.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: 60, height: 90))
        UIColor.blue.setFill()
        UIRectFill(CGRect(x: 60, y: 0, width: 60, height: 90))
        UIColor.yellow.setFill()
        UIRectFill(CGRect(x: 0, y: 90, width: 60, height: 90))
        UIColor.green.setFill()
        UIRectFill(CGRect(x: 60, y: 90, width: 60, height: 90))
    }
    return try #require(image.cgImage)
}

private func samplePixels(_ image: CGImage) throws -> [[UInt8]] {
    let width = 60
    let height = 60
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let rendered = pixels.withUnsafeMutableBytes { bytes in
        guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
    #expect(rendered)
    return [(15, 15), (45, 15), (15, 45), (45, 45)].map { x, y in
        let index = (y * width + x) * 4
        return Array(pixels[index..<(index + 3)])
    }
}

@Test @MainActor func scanPDFPreservesPageOrderOrientationAndGeometry() async throws {
    let source = try quadrantImage()
    let orientations: [(UIImage.Orientation, CGImagePropertyOrientation)] = [
        (.up, .up), (.upMirrored, .upMirrored), (.right, .right), (.rightMirrored, .rightMirrored),
        (.down, .down), (.downMirrored, .downMirrored), (.left, .left), (.leftMirrored, .leftMirrored)
    ]
    var progress: [Int] = []
    let file = try await ScanPDFRenderer.render(pageCount: orientations.count) { index in
        let uiImage = UIImage(cgImage: source, scale: 1, orientation: orientations[index].0)
        return try ScanPage(image: uiImage)
    } progress: { completed, _ in progress.append(completed) }
    #expect(progress == Array(1...orientations.count))
    defer { removeTestScan(file) }
    let document = try #require(PDFDocument(url: file.url))
    #expect(document.pageCount == orientations.count)
    for (index, orientation) in orientations.enumerated() {
        let page = try #require(document.page(at: index))
        let bounds = page.bounds(for: .mediaBox)
        let rotated = orientation.1 == .right || orientation.1 == .rightMirrored
            || orientation.1 == .left || orientation.1 == .leftMirrored
        #expect(abs(bounds.width - (rotated ? 792 : 528)) < 0.1)
        #expect(abs(bounds.height - (rotated ? 528 : 792)) < 0.1)
        let expectedSize = CGSize(width: bounds.width / 4, height: bounds.height / 4)
        let expected = UIGraphicsImageRenderer(size: expectedSize).image { _ in
            UIImage(cgImage: source, scale: 1, orientation: orientation.0)
                .draw(in: CGRect(origin: .zero, size: expectedSize))
        }
        let actual = page.thumbnail(of: expectedSize, for: .mediaBox)
        let actualPixels = try samplePixels(try #require(actual.cgImage))
        let expectedPixels = try samplePixels(try #require(expected.cgImage))
        for (actual, expected) in zip(actualPixels, expectedPixels) {
            #expect(zip(actual, expected).allSatisfy { abs(Int($0) - Int($1)) < 20 })
        }
    }
}

@Test @MainActor func scanPhotoPDFSizeRemainsPractical() async throws {
    let width = 800
    let height = 1200
    var pixels = [UInt8](repeating: 255, count: width * height * 4)
    var state: UInt32 = 12345
    for index in stride(from: 0, to: pixels.count, by: 4) {
        state = state &* 1_664_525 &+ 1_013_904_223
        pixels[index] = UInt8(truncatingIfNeeded: state >> 24)
        pixels[index + 1] = UInt8(truncatingIfNeeded: state >> 16)
        pixels[index + 2] = UInt8(truncatingIfNeeded: state >> 8)
    }
    let provider = try #require(CGDataProvider(data: Data(pixels) as CFData))
    let image = try #require(CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                     bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                     provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    let file = try await ScanPDFRenderer.render(pageCount: 1) { _ in
        ScanPage(image: image)
    } progress: { _, _ in }
    defer { removeTestScan(file) }
    let size = try #require(FileManager.default.attributesOfItem(atPath: file.url.path)[.size] as? NSNumber)
    #expect(size.intValue < 1_700_000)
}

@Test @MainActor func scanLimitsEmbeddedImageDimensions() async throws {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let source = UIGraphicsImageRenderer(size: CGSize(width: 4000, height: 100), format: format).image { _ in
        UIColor.black.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: 4000, height: 100))
    }
    let file = try await ScanPDFRenderer.render(pageCount: 1) { _ in
        try ScanPage(image: source)
    } progress: { _, _ in }
    defer { removeTestScan(file) }
    let document = try #require(PDFDocument(url: file.url))
    let page = try #require(document.page(at: 0)?.pageRef)
    let dictionary = try #require(page.dictionary)
    var resources: CGPDFDictionaryRef?
    #expect(CGPDFDictionaryGetDictionary(dictionary, "Resources", &resources))
    var objects: CGPDFDictionaryRef?
    #expect(CGPDFDictionaryGetDictionary(try #require(resources), "XObject", &objects))
    let sizes = ImageSizes()
    CGPDFDictionaryApplyFunction(try #require(objects), { _, object, info in
        guard let info else { return }
        var stream: CGPDFStreamRef?
        guard CGPDFObjectGetValue(object, .stream, &stream), let stream,
              let dictionary = CGPDFStreamGetDictionary(stream) else { return }
        var width: CGPDFInteger = 0
        var height: CGPDFInteger = 0
        if CGPDFDictionaryGetInteger(dictionary, "Width", &width),
           CGPDFDictionaryGetInteger(dictionary, "Height", &height) {
            Unmanaged<ImageSizes>.fromOpaque(info).takeUnretainedValue().values.append((width, height))
        }
    }, Unmanaged.passUnretained(sizes).toOpaque())
    #expect(sizes.values.contains { $0.0 == 3000 && $0.1 == 75 })
}

private final class ImageSizes {
    var values: [(CGPDFInteger, CGPDFInteger)] = []
}

@Test @MainActor func scanFailsForNoPagesAndUnreadablePage() async throws {
    await #expect(throws: ScanError.noPages) {
        try await ScanPDFRenderer.render(pageCount: 0) { _ in throw TestScanError.expected } progress: { _, _ in }
    }
    await #expect(throws: TestScanError.expected) {
        try await ScanPDFRenderer.render(pageCount: 1) { _ in throw TestScanError.expected } progress: { _, _ in }
    }
}

@Test @MainActor func scanFailureRemovesPartialPDF() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("PlainSign-scan-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { removeTestDirectory(root) }
    await #expect(throws: TestScanError.expected) {
        try await ScanPDFRenderer.render(pageCount: 1, temporaryDirectory: root) { _ in
            throw TestScanError.expected
        } progress: { _, _ in }
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
    let missingRoot = root.appendingPathComponent("missing")
    await #expect(throws: (any Error).self) {
        try await ScanPDFRenderer.render(pageCount: 1, temporaryDirectory: missingRoot) { _ in
            throw TestScanError.expected
        } progress: { _, _ in }
    }
}

@Test @MainActor func cancellingScanStopsBeforeTheNextPage() async throws {
    let image = try quadrantImage()
    var requested: [Int] = []
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("PlainSign-scan-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { removeTestDirectory(root) }
    let task = Task {
        try await ScanPDFRenderer.render(pageCount: 3, temporaryDirectory: root) { index in
            requested.append(index)
            if index == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            return ScanPage(image: image)
        } progress: { _, _ in }
    }
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(requested == [0, 1])
    #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
}

@Test @MainActor func scannedPDFCanBeStoredAndSigned() async throws {
    let image = try quadrantImage()
    let file = try await ScanPDFRenderer.render(pageCount: 1) { _ in
        ScanPage(image: image)
    } progress: { _, _ in }
    defer {
        if FileManager.default.fileExists(atPath: file.directory.path) { removeTestScan(file) }
    }
    let data = try Data(contentsOf: file.url)
    #if !targetEnvironment(simulator)
    let attributes = try FileManager.default.attributesOfItem(atPath: file.url.path)
    #expect(attributes[.protectionKey] as? String == FileProtectionType.complete.rawValue)
    #endif
    let prepared = try DocumentStore.prepareScan(file)
    #expect(!FileManager.default.fileExists(atPath: file.directory.path))
    let url = try DocumentStore.url(for: prepared.id)
    defer { removeTestFile(url) }
    let saved = try Data(contentsOf: url)
    #expect(saved == data)
    #expect(prepared.originalHash == DocumentStore.digest(data))
    #if !targetEnvironment(simulator)
    #expect(try FileManager.default.attributesOfItem(atPath: url.path)[.protectionKey] as? String == FileProtectionType.complete.rawValue)
    #endif
    let signature = CapturedSignature(strokes: [[CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.9, y: 0.9)]],
                                      aspectRatio: 2, relativeLineWidth: 0.03)
    let placement = SignaturePlacement(pageIndex: 0, center: CGPoint(x: 200, y: 300),
                                       right: CGVector(dx: 1, dy: 0), down: CGVector(dx: 0, dy: -1))
    let output = try SignatureExporter.export(original: saved, signature: signature,
                                              placement: placement, widthFraction: 0.35)
    let outputPage = try #require(PDFDocument(data: output)?.page(at: 0))
    #expect(outputPage.annotations.contains { $0.type == "Ink" })
    #expect(try Data(contentsOf: url) == saved)
}

@Test @MainActor func cancelledScanSaveRemovesTemporaryFile() async throws {
    let image = try quadrantImage()
    let file = try await ScanPDFRenderer.render(pageCount: 1) { _ in
        ScanPage(image: image)
    } progress: { _, _ in }
    defer {
        if FileManager.default.fileExists(atPath: file.directory.path) { removeTestScan(file) }
    }
    let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try DocumentStore.prepareScan(file)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(!FileManager.default.fileExists(atPath: file.directory.path))
}

@Test @MainActor func invalidScanSaveRemovesTemporaryFile() async throws {
    let image = try quadrantImage()
    let file = try await ScanPDFRenderer.render(pageCount: 1) { _ in
        ScanPage(image: image)
    } progress: { _, _ in }
    defer {
        if FileManager.default.fileExists(atPath: file.directory.path) { removeTestScan(file) }
    }
    try Data("invalid".utf8).write(to: file.url)
    #expect(throws: DocumentStore.Failure.invalidPDF) { try DocumentStore.prepareScan(file) }
    #expect(!FileManager.default.fileExists(atPath: file.directory.path))
}

@Test func scanSaveCleanupFailuresAreReported() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("PlainSign-scan-test-\(UUID().uuidString)")
    try Data("test".utf8).write(to: url)
    try DocumentStore.cleanupAfterFailedSave(at: url, underlying: TestScanError.expected)
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(throws: DocumentCleanupFailure.self) {
        try DocumentStore.cleanupAfterFailedSave(at: url, underlying: TestScanError.expected)
    }
    let missing = TemporaryScannedPDF(directory: url, url: url.appendingPathComponent("Scan.pdf"))
    #expect(throws: CleanupFailure.self) { try DocumentStore.prepareScan(missing) }
}

private func removeTestScan(_ file: TemporaryScannedPDF) {
    do { try file.remove() }
    catch { Issue.record("Couldn't remove test scan: \(error)") }
}

private func removeTestDirectory(_ url: URL) {
    do { try FileManager.default.removeItem(at: url) }
    catch { Issue.record("Couldn't remove test directory: \(error)") }
}

private func removeTestFile(_ url: URL) {
    do { try FileManager.default.removeItem(at: url) }
    catch { Issue.record("Couldn't remove test file: \(error)") }
}
