import Foundation
import PDFKit
import UIKit

enum SignatureExporter {
    static func annotation(signature: CapturedSignature, placement: SignaturePlacement,
                           page: PDFPage, widthFraction: CGFloat) throws -> PDFAnnotation {
        let geometry = try SignatureGeometry(signature: signature, placement: placement,
                                             cropBox: page.bounds(for: .cropBox), widthFraction: widthFraction)
        let annotation = PDFAnnotation(bounds: geometry.bounds, forType: .ink, withProperties: nil)
        annotation.color = .black
        annotation.shouldDisplay = true
        annotation.shouldPrint = true
        let border = PDFBorder()
        border.lineWidth = geometry.lineWidth
        annotation.border = border
        for points in geometry.paths {
            guard let first = points.first else { throw SigningError.emptySignature }
            let path = UIBezierPath()
            path.move(to: first)
            if points.count == 1 {
                path.addLine(to: CGPoint(x: first.x + 0.01, y: first.y + 0.01))
            } else {
                for point in points.dropFirst() { path.addLine(to: point) }
            }
            annotation.add(path)
        }
        return annotation
    }

    static func export(original: Data, signature: CapturedSignature,
                       placement: SignaturePlacement, widthFraction: CGFloat) throws -> Data {
        try Task.checkCancellation()
        guard let document = PDFDocument(data: original), !document.isLocked,
              document.pageCount > 0 else { throw SigningError.invalidDocument }
        guard document.allowsCommenting else { throw SigningError.protectedDocument }
        guard placement.pageIndex >= 0, placement.pageIndex < document.pageCount,
              let page = document.page(at: placement.pageIndex) else { throw SigningError.invalidPlacement }
        let previousCount = page.annotations.count
        let signatureAnnotation = try annotation(signature: signature, placement: placement,
                                                page: page, widthFraction: widthFraction)
        let expectedBounds = signatureAnnotation.bounds
        page.addAnnotation(signatureAnnotation)
        try Task.checkCancellation()
        guard let data = document.dataRepresentation(),
              let reopened = PDFDocument(data: data), reopened.pageCount == document.pageCount,
              let signedPage = reopened.page(at: placement.pageIndex),
              signedPage.annotations.count == previousCount + 1,
              signedPage.annotations.contains(where: {
                  $0.type == "Ink" && ($0.paths?.count ?? 0) == signature.strokes.count
                      && abs($0.bounds.minX - expectedBounds.minX) < 0.1
                      && abs($0.bounds.minY - expectedBounds.minY) < 0.1
                      && abs($0.bounds.width - expectedBounds.width) < 0.1
                      && abs($0.bounds.height - expectedBounds.height) < 0.1
              })
        else { throw SigningError.exportFailed }
        try Task.checkCancellation()
        return data
    }

    static func prepareShare(original: Data, signature: CapturedSignature,
                             placement: SignaturePlacement, widthFraction: CGFloat) throws -> TemporarySignedPDF {
        let data = try export(original: original, signature: signature,
                              placement: placement, widthFraction: widthFraction)
        try Task.checkCancellation()
        let file = try TemporarySignedPDF.create(data: data)
        do {
            try Task.checkCancellation()
            return file
        } catch {
            do {
                try file.remove()
            } catch let cleanupError {
                throw CleanupFailure(underlying: error, cleanup: cleanupError)
            }
            throw error
        }
    }
}
