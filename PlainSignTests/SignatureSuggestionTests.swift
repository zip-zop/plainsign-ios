import PDFKit
import SwiftUI
import Testing
import UIKit
@testable import PlainSign

@MainActor
private func suggestionPDF(label: String = "Signature", includeLine: Bool = true, scanned: Bool = false,
                           rotation: Int = 0) throws -> Data {
    let bounds = CGRect(x: 0, y: 0, width: 400, height: 400)
    func drawForm() {
        UIColor.white.setFill()
        UIRectFill(bounds)
        ("SIGNATURE" as NSString).draw(at: CGPoint(x: 40, y: 210),
                                       withAttributes: [.font: UIFont.boldSystemFont(ofSize: 14)])
        (label as NSString).draw(at: CGPoint(x: 40, y: 275),
                                 withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
        if includeLine {
            let line = UIBezierPath()
            line.move(to: CGPoint(x: 40, y: 190))
            line.addLine(to: CGPoint(x: 360, y: 190))
            line.move(to: CGPoint(x: 40, y: 265))
            line.addLine(to: CGPoint(x: 205, y: 265))
            line.move(to: CGPoint(x: 240, y: 265))
            line.addLine(to: CGPoint(x: 350, y: 265))
            line.lineWidth = 1
            UIColor.lightGray.setStroke()
            line.stroke()
        }
    }
    let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
        context.beginPage()
        if scanned {
            let image = UIGraphicsImageRenderer(size: bounds.size).image { _ in drawForm() }
            image.draw(in: bounds)
        } else {
            drawForm()
        }
    }
    let document = try #require(PDFDocument(data: data))
    let page = try #require(document.page(at: 0))
    page.setBounds(CGRect(x: 20, y: 30, width: 350, height: 350), for: .cropBox)
    page.rotation = rotation
    return try #require(document.dataRepresentation())
}

@Test @MainActor func findsSignatureLineWithoutHighlightingDateOrHeading() throws {
    for rotation in [0, 90, 180, 270] {
        let results = try SignatureSuggestions.find(in: suggestionPDF(rotation: rotation))
        #expect(results.count == 1)
        let rect = try #require(results.first?.bounds)
        #expect(abs(rect.minX - 40) < 3)
        #expect(abs(rect.minY - 137) < 4)
        #expect(abs(rect.width - 165) < 4)
        #expect(rect.height >= 30)
    }
}

@Test @MainActor func doesNotSuggestUnlabelledOrMissingLines() throws {
    #expect(try SignatureSuggestions.find(in: suggestionPDF(label: "Date")).isEmpty)
    #expect(try SignatureSuggestions.find(in: suggestionPDF(includeLine: false)).isEmpty)
}

@Test @MainActor func findsSignatureOnScannedForm() throws {
    let data = try suggestionPDF(scanned: true)
    let document = try #require(PDFDocument(data: data))
    #expect(document.page(at: 0)?.string?.isEmpty != false)
    let results = try SignatureSuggestions.find(in: data)
    let rect = try #require(results.first?.bounds)
    #expect(results.count == 1)
    #expect(abs(rect.minX - 40) < 5)
    #expect(abs(rect.minY - 137) < 6)
}

@Test @MainActor func signatureWidgetIsSuggested() throws {
    let original = try suggestionPDF(label: "Date", includeLine: false)
    let document = try #require(PDFDocument(data: original))
    let page = try #require(document.page(at: 0))
    let field = PDFAnnotation(bounds: CGRect(x: 50, y: 100, width: 160, height: 40), forType: .widget, withProperties: nil)
    field.widgetFieldType = .signature
    page.addAnnotation(field)
    let data = try #require(document.dataRepresentation())
    let results = try SignatureSuggestions.find(in: data)
    #expect(results == [SignatureSuggestion(pageIndex: 0, bounds: field.bounds)])
}

@Test @MainActor func highlightsStayOutOfSharedPDF() throws {
    let original = try suggestionPDF()
    let document = try #require(PDFDocument(data: original))
    let page = try #require(document.page(at: 0))
    let suggestions = try SignatureSuggestions.find(in: original)
    let component = SigningPDFView(document: document, signature: nil, placement: .constant(nil),
                                   widthFraction: 0.35, suggestions: suggestions,
                                   suggestionColor: .yellow, onError: { _ in Issue.record("Unexpected preview error") })
    let coordinator = component.makeCoordinator()
    let view = PDFView()
    view.document = document
    coordinator.updatePreview(in: view)
    #expect(page.annotations.count == 1)
    #expect(page.annotations.first?.shouldPrint == false)
    let signature = CapturedSignature(strokes: [[CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.9, y: 0.9)]],
                                      aspectRatio: 2, relativeLineWidth: 0.03)
    let placement = SignaturePlacement(pageIndex: 0, center: CGPoint(x: 120, y: 160),
                                       right: CGVector(dx: 1, dy: 0), down: CGVector(dx: 0, dy: -1))
    let output = try SignatureExporter.export(original: original, signature: signature,
                                              placement: placement, widthFraction: 0.35)
    let exportedPage = try #require(PDFDocument(data: output)?.page(at: 0))
    #expect(exportedPage.annotations.count == 1)
    #expect(exportedPage.annotations.first?.type == "Ink")
    coordinator.parent = SigningPDFView(document: document, signature: nil, placement: .constant(nil),
                                        widthFraction: 0.35, suggestions: [], suggestionColor: .yellow, onError: { _ in })
    coordinator.updatePreview(in: view)
    #expect(page.annotations.isEmpty)
}

@Test @MainActor func suggestionScanHonorsCancellation() async throws {
    let data = try suggestionPDF()
    let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try SignatureSuggestions.find(in: data)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
}
