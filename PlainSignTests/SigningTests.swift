import Foundation
import PDFKit
import PencilKit
import Testing
import UIKit
@testable import PlainSign

private let testSignature = CapturedSignature(
    strokes: [[CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.9, y: 0.9)]],
    aspectRatio: 2,
    relativeLineWidth: 0.03
)

private func testPDF() throws -> Data {
    let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 400, height: 500))
        .pdfData { context in
            context.beginPage()
            ("Original text" as NSString).draw(at: CGPoint(x: 40, y: 120),
                                               withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
            context.beginPage()
            ("Second page" as NSString).draw(at: CGPoint(x: 40, y: 40),
                                              withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
        }
    let document = try #require(PDFDocument(data: data))
    let page = try #require(document.page(at: 0))
    page.setBounds(CGRect(x: 20, y: 30, width: 300, height: 400), for: .cropBox)
    let note = PDFAnnotation(bounds: CGRect(x: 40, y: 60, width: 20, height: 20), forType: .text, withProperties: nil)
    note.contents = "Existing note"
    page.addAnnotation(note)
    return try #require(document.dataRepresentation())
}

@Test func signatureGeometryRespectsCropAndRotations() throws {
    let crop = CGRect(x: 20, y: 30, width: 300, height: 400)
    let directions: [(CGVector, CGVector)] = [
        (CGVector(dx: 1, dy: 0), CGVector(dx: 0, dy: -1)),
        (CGVector(dx: 0, dy: 1), CGVector(dx: 1, dy: 0)),
        (CGVector(dx: -1, dy: 0), CGVector(dx: 0, dy: 1)),
        (CGVector(dx: 0, dy: -1), CGVector(dx: -1, dy: 0))
    ]
    for (right, down) in directions {
        let placement = SignaturePlacement(pageIndex: 0, center: CGPoint(x: -100, y: 800), right: right, down: down)
        let geometry = try SignatureGeometry(signature: testSignature, placement: placement, cropBox: crop, widthFraction: 0.5)
        #expect(crop.contains(geometry.bounds))
        let first = try #require(geometry.paths.first?.first)
        let last = try #require(geometry.paths.first?.last)
        let visualWidth = abs(right.dx) * crop.width + abs(right.dy) * crop.height
        let width = visualWidth * 0.5
        let height = width / testSignature.aspectRatio
        #expect(abs((last.x - first.x) - 0.8 * (right.dx * width + down.dx * height)) < 0.001)
        #expect(abs((last.y - first.y) - 0.8 * (right.dy * width + down.dy * height)) < 0.001)
    }
}

@Test @MainActor func pencilDrawingBecomesNormalizedSignature() throws {
    let points = [
        PKStrokePoint(location: CGPoint(x: 40, y: 50), timeOffset: 0, size: CGSize(width: 3, height: 3),
                      opacity: 1, force: 1, azimuth: 0, altitude: 1),
        PKStrokePoint(location: CGPoint(x: 100, y: 80), timeOffset: 1, size: CGSize(width: 3, height: 3),
                      opacity: 1, force: 1, azimuth: 0, altitude: 1)
    ]
    let stroke = PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date()))
    let signature = try CapturedSignature(drawing: PKDrawing(strokes: [stroke]))
    let placement = SignaturePlacement(pageIndex: 0, center: CGPoint(x: 150, y: 150),
                                       right: CGVector(dx: 1, dy: 0), down: CGVector(dx: 0, dy: -1))
    _ = try SignatureGeometry(signature: signature, placement: placement,
                              cropBox: CGRect(x: 0, y: 0, width: 300, height: 400), widthFraction: 0.35)
    #expect(signature.strokes.first?.count ?? 0 > 1)
}

@Test @MainActor func pdfViewConversionsKeepSignatureUprightAtEveryRotation() throws {
    let data = try testPDF()
    for rotation in [0, 90, 180, 270] {
        let document = try #require(PDFDocument(data: data))
        let page = try #require(document.page(at: 0))
        page.rotation = rotation
        let view = PDFView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        view.displayBox = .cropBox
        view.autoScales = true
        view.document = document
        view.layoutIfNeeded()
        let center = CGPoint(x: page.bounds(for: .cropBox).midX, y: page.bounds(for: .cropBox).midY)
        let screen = view.convert(center, from: page)
        let screenRight = view.convert(CGPoint(x: screen.x + 1, y: screen.y), to: page)
        let screenDown = view.convert(CGPoint(x: screen.x, y: screen.y + 1), to: page)
        let rightLength = hypot(screenRight.x - center.x, screenRight.y - center.y)
        let downLength = hypot(screenDown.x - center.x, screenDown.y - center.y)
        #expect(rightLength > 0)
        #expect(downLength > 0)
        let placement = SignaturePlacement(
            pageIndex: 0, center: center,
            right: CGVector(dx: (screenRight.x - center.x) / rightLength, dy: (screenRight.y - center.y) / rightLength),
            down: CGVector(dx: (screenDown.x - center.x) / downLength, dy: (screenDown.y - center.y) / downLength))
        let geometry = try SignatureGeometry(signature: testSignature, placement: placement,
                                             cropBox: page.bounds(for: .cropBox), widthFraction: 0.35)
        let first = try #require(geometry.paths.first?.first)
        let last = try #require(geometry.paths.first?.last)
        let screenFirst = view.convert(CGPoint(x: first.x + geometry.bounds.minX, y: first.y + geometry.bounds.minY), from: page)
        let screenLast = view.convert(CGPoint(x: last.x + geometry.bounds.minX, y: last.y + geometry.bounds.minY), from: page)
        #expect(screenLast.x > screenFirst.x)
        #expect(screenLast.y > screenFirst.y)
        let rotatedOriginal = try #require(document.dataRepresentation())
        let output = try SignatureExporter.export(original: rotatedOriginal, signature: testSignature,
                                                  placement: placement, widthFraction: 0.35)
        let reopened = try #require(PDFDocument(data: output))
        let signedPage = try #require(reopened.page(at: 0))
        #expect(signedPage.rotation == rotation)
        let ink = try #require(signedPage.annotations.first { $0.type == "Ink" })
        #expect(abs(ink.bounds.minX - geometry.bounds.minX) < 0.1)
        #expect(abs(ink.bounds.minY - geometry.bounds.minY) < 0.1)
        #expect((ink.paths?.count ?? 0) == 1)
    }
}

@Test @MainActor func exportPreservesOriginalAndVisiblePDFContent() throws {
    let original = try testPDF()
    let originalCopy = original
    let placement = SignaturePlacement(pageIndex: 0, center: CGPoint(x: 180, y: 240),
                                       right: CGVector(dx: 1, dy: 0), down: CGVector(dx: 0, dy: -1))
    let output = try SignatureExporter.export(original: original, signature: testSignature,
                                              placement: placement, widthFraction: 0.35)
    #expect(original == originalCopy)
    let before = try #require(PDFDocument(data: original))
    let after = try #require(PDFDocument(data: output))
    #expect(after.pageCount == 2)
    let beforePage = try #require(before.page(at: 0))
    let afterPage = try #require(after.page(at: 0))
    #expect(beforePage.annotations.contains { $0.contents == "Existing note" })
    #expect(afterPage.annotations.count == beforePage.annotations.count + 1)
    #expect(afterPage.annotations.contains { $0.contents == "Existing note" })
    #expect(afterPage.string?.contains("Original text") == true)
    #expect(after.page(at: 1)?.string?.contains("Second page") == true)
    #expect(afterPage.bounds(for: .cropBox) == beforePage.bounds(for: .cropBox))
    let beforeInk = darkPixelCount(beforePage)
    let afterInk = darkPixelCount(afterPage)
    #expect(afterInk > beforeInk + 40)
}

private func darkPixelCount(_ page: PDFPage) -> Int {
    let width = 400
    let height = 500
    var pixels = [UInt8](repeating: 255, count: width * height * 4)
    pixels.withUnsafeMutableBytes { bytes in
        guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        context.setFillColor(UIColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        page.draw(with: .mediaBox, to: context)
    }
    return stride(from: 0, to: pixels.count, by: 4).filter {
        pixels[$0] < 100 && pixels[$0 + 1] < 100 && pixels[$0 + 2] < 100
    }.count
}

@Test func temporaryExportFailuresAreReported() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    #expect(throws: (any Error).self) { try TemporarySignedPDF.create(data: Data("PDF".utf8), in: root) }
    let file = try TemporarySignedPDF.create(data: Data("PDF".utf8))
    #expect(try Data(contentsOf: file.url) == Data("PDF".utf8))
    try file.remove()
    #expect(!FileManager.default.fileExists(atPath: file.url.path))
    #expect(throws: (any Error).self) { try file.remove() }
}

@Test func invalidExportInputsFail() throws {
    let placement = SignaturePlacement(pageIndex: 2, center: CGPoint(x: 100, y: 100),
                                       right: CGVector(dx: 1, dy: 0), down: CGVector(dx: 0, dy: -1))
    #expect(throws: SigningError.invalidDocument) {
        try SignatureExporter.export(original: Data("not a PDF".utf8), signature: testSignature,
                                     placement: placement, widthFraction: 0.35)
    }
    let original = try testPDF()
    #expect(throws: SigningError.invalidPlacement) {
        try SignatureExporter.export(original: original, signature: testSignature,
                                     placement: placement, widthFraction: 0.35)
    }
}

@Test func cancelledExportDoesNotSucceed() async throws {
    let original = try testPDF()
    let placement = SignaturePlacement(pageIndex: 0, center: CGPoint(x: 100, y: 100),
                                       right: CGVector(dx: 1, dy: 0), down: CGVector(dx: 0, dy: -1))
    let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try SignatureExporter.prepareShare(original: original, signature: testSignature,
                                                  placement: placement, widthFraction: 0.35)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
}
