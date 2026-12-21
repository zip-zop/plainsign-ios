import CoreImage
import Foundation
import ImageIO
import PDFKit
import UIKit
import UniformTypeIdentifiers

struct ScanPage: Sendable {
    let image: CGImage
    let orientation: CGImagePropertyOrientation

    @MainActor init(image: UIImage) throws {
        guard let cgImage = image.cgImage else { throw ScanError.unreadablePage }
        self.image = cgImage
        switch image.imageOrientation {
        case .up: orientation = .up
        case .down: orientation = .down
        case .left: orientation = .left
        case .right: orientation = .right
        case .upMirrored: orientation = .upMirrored
        case .downMirrored: orientation = .downMirrored
        case .leftMirrored: orientation = .leftMirrored
        case .rightMirrored: orientation = .rightMirrored
        @unknown default: throw ScanError.unreadablePage
        }
    }

    init(image: CGImage, orientation: CGImagePropertyOrientation = .up) {
        self.image = image
        self.orientation = orientation
    }
}

enum ScanPDFRenderer {
    @MainActor
    static func render(pageCount: Int, temporaryDirectory: URL = FileManager.default.temporaryDirectory,
                       pageAt: (Int) throws -> ScanPage,
                       progress: (Int, Int) -> Void) async throws -> TemporaryScannedPDF {
        guard pageCount > 0 else { throw ScanError.noPages }
        try Task.checkCancellation()
        let writer = try ScanPDFWriter(temporaryDirectory: temporaryDirectory)
        do {
            for index in 0..<pageCount {
                try Task.checkCancellation()
                let page = try pageAt(index)
                try await writer.append(page)
                try Task.checkCancellation()
                progress(index + 1, pageCount)
            }
            return try await writer.finish(expectedPages: pageCount)
        } catch {
            do {
                try await writer.discard()
            } catch let cleanupError {
                throw CleanupFailure(underlying: error, cleanup: cleanupError)
            }
            throw error
        }
    }
}

struct TemporaryScannedPDF: Sendable {
    let directory: URL
    let url: URL

    func remove() throws {
        try FileManager.default.removeItem(at: directory)
    }
}

private actor ScanPDFWriter {
    private let file: TemporaryScannedPDF
    private let pdf: CGContext
    private let imageContext = CIContext()
    private var pageCount = 0
    private var closed = false

    init(temporaryDirectory: URL) throws {
        let directory = temporaryDirectory
            .appendingPathComponent("PlainSign-scan-\(UUID().uuidString)", isDirectory: true)
        let file = TemporaryScannedPDF(directory: directory, url: directory.appendingPathComponent("Scan.pdf"))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                attributes: [.protectionKey: FileProtectionType.complete])
        do {
            try Data().write(to: file.url, options: [.atomic, .completeFileProtection])
            guard let consumer = CGDataConsumer(url: file.url as CFURL),
                  let pdf = CGContext(consumer: consumer, mediaBox: nil, nil) else {
                throw ScanError.renderFailed
            }
            self.file = file
            self.pdf = pdf
        } catch {
            do {
                try file.remove()
            } catch let cleanupError {
                throw CleanupFailure(underlying: error, cleanup: cleanupError)
            }
            throw error
        }
    }

    func append(_ page: ScanPage) throws {
        try Task.checkCancellation()
        let oriented = CIImage(cgImage: page.image).oriented(page.orientation)
        let extent = oriented.extent.standardized
        guard extent.width.isFinite, extent.height.isFinite, extent.width > 0, extent.height > 0 else {
            throw ScanError.unreadablePage
        }
        let scale = min(1, 3000 / max(extent.width, extent.height))
        let normalized = oriented
            .transformed(by: CGAffineTransform(translationX: -extent.minX, y: -extent.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let imageBounds = CGRect(x: 0, y: 0, width: max(1, (extent.width * scale).rounded(.down)),
                                 height: max(1, (extent.height * scale).rounded(.down)))
        guard let rendered = imageContext.createCGImage(normalized, from: imageBounds) else {
            throw ScanError.renderFailed
        }
        let jpeg = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(jpeg, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ScanError.renderFailed
        }
        CGImageDestinationAddImage(destination, rendered, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(destination),
              let source = CGImageSourceCreateWithData(jpeg, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ScanError.renderFailed
        }
        try Task.checkCancellation()
        let limit = imageBounds.width > imageBounds.height
            ? CGSize(width: 792, height: 612) : CGSize(width: 612, height: 792)
        let pageScale = min(limit.width / imageBounds.width, limit.height / imageBounds.height)
        var bounds = CGRect(x: 0, y: 0, width: imageBounds.width * pageScale, height: imageBounds.height * pageScale)
        let box = Data(bytes: &bounds, count: MemoryLayout<CGRect>.size)
        pdf.beginPDFPage([kCGPDFContextMediaBox as String: box] as CFDictionary)
        pdf.interpolationQuality = .high
        pdf.draw(image, in: bounds)
        pdf.endPDFPage()
        pageCount += 1
    }

    func finish(expectedPages: Int) throws -> TemporaryScannedPDF {
        try Task.checkCancellation()
        pdf.closePDF()
        closed = true
        guard let document = PDFDocument(url: file.url), document.pageCount == expectedPages,
              pageCount == expectedPages else { throw ScanError.renderFailed }
        try Task.checkCancellation()
        return file
    }

    func discard() throws {
        if !closed {
            pdf.closePDF()
            closed = true
        }
        try file.remove()
    }
}

enum ScanError: LocalizedError {
    case noPages, unreadablePage, renderFailed, storageFailed

    var errorDescription: String? {
        switch self {
        case .noPages: "No pages were scanned."
        case .unreadablePage: "A scanned page could not be read."
        case .renderFailed: "The scanned PDF could not be created."
        case .storageFailed: "The scanned PDF could not be saved."
        }
    }
}
