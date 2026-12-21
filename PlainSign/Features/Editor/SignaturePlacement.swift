import CoreGraphics
import Foundation
import PencilKit

struct CapturedSignature: Sendable {
    let strokes: [[CGPoint]]
    let aspectRatio: CGFloat
    let relativeLineWidth: CGFloat

    @MainActor
    init(drawing: PKDrawing) throws {
        let bounds = drawing.bounds
        guard !drawing.strokes.isEmpty, bounds.width > 0, bounds.height > 0 else {
            throw SigningError.emptySignature
        }
        var paths: [[CGPoint]] = []
        var widths: [CGFloat] = []
        for stroke in drawing.strokes {
            let points = stroke.path.interpolatedPoints(by: .distance(1)).map { point in
                let position = point.location.applying(stroke.transform)
                return CGPoint(x: (position.x - bounds.minX) / bounds.width,
                               y: (position.y - bounds.minY) / bounds.height)
            }
            if !points.isEmpty {
                paths.append(points)
                widths.append(stroke.path[0].size.width)
            }
        }
        guard !paths.isEmpty else { throw SigningError.emptySignature }
        self.strokes = paths
        self.aspectRatio = bounds.width / bounds.height
        self.relativeLineWidth = (widths.reduce(0, +) / CGFloat(widths.count)) / bounds.width
    }

    init(strokes: [[CGPoint]], aspectRatio: CGFloat, relativeLineWidth: CGFloat) {
        self.strokes = strokes
        self.aspectRatio = aspectRatio
        self.relativeLineWidth = relativeLineWidth
    }
}

struct SignaturePlacement: Sendable, Equatable {
    let pageIndex: Int
    var center: CGPoint
    let right: CGVector
    let down: CGVector
}

struct SignatureGeometry {
    let bounds: CGRect
    let paths: [[CGPoint]]
    let lineWidth: CGFloat

    init(signature: CapturedSignature, placement: SignaturePlacement, cropBox: CGRect, widthFraction: CGFloat) throws {
        let crop = cropBox.standardized
        let numbers = [crop.minX, crop.minY, crop.width, crop.height, placement.center.x, placement.center.y,
                       placement.right.dx, placement.right.dy, placement.down.dx, placement.down.dy,
                       signature.aspectRatio, signature.relativeLineWidth, widthFraction]
        guard numbers.allSatisfy(\.isFinite), crop.width > 0, crop.height > 0,
              signature.aspectRatio > 0, signature.relativeLineWidth > 0,
              (0.1...0.8).contains(widthFraction),
              abs(hypot(placement.right.dx, placement.right.dy) - 1) < 0.001,
              abs(hypot(placement.down.dx, placement.down.dy) - 1) < 0.001,
              abs(placement.right.dx * placement.down.dx + placement.right.dy * placement.down.dy) < 0.001,
              !signature.strokes.isEmpty,
              signature.strokes.allSatisfy({ !$0.isEmpty && $0.allSatisfy {
                  $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y)
              } }) else { throw SigningError.invalidPlacement }

        let visualWidth = abs(placement.right.dx) * crop.width + abs(placement.right.dy) * crop.height
        let visualHeight = abs(placement.down.dx) * crop.width + abs(placement.down.dy) * crop.height
        let width = min(visualWidth * widthFraction, visualHeight * signature.aspectRatio)
        let height = width / signature.aspectRatio
        guard width.isFinite, height.isFinite, width > 0, height > 0 else {
            throw SigningError.invalidPlacement
        }
        let halfWidth = (abs(placement.right.dx) * width + abs(placement.down.dx) * height) / 2
        let halfHeight = (abs(placement.right.dy) * width + abs(placement.down.dy) * height) / 2
        let center = CGPoint(x: min(max(placement.center.x, crop.minX + halfWidth), crop.maxX - halfWidth),
                             y: min(max(placement.center.y, crop.minY + halfHeight), crop.maxY - halfHeight))
        let rect = CGRect(x: center.x - halfWidth, y: center.y - halfHeight,
                          width: halfWidth * 2, height: halfHeight * 2)
        self.bounds = rect
        self.lineWidth = min(width * signature.relativeLineWidth, min(width, height) / 2)
        self.paths = signature.strokes.map { stroke in
            stroke.map { point in
                let x = (point.x - 0.5) * width
                let y = (point.y - 0.5) * height
                return CGPoint(x: center.x + placement.right.dx * x + placement.down.dx * y - rect.minX,
                               y: center.y + placement.right.dy * x + placement.down.dy * y - rect.minY)
            }
        }
    }
}

enum SigningError: LocalizedError {
    case emptySignature, invalidPlacement, invalidDocument, protectedDocument, exportFailed

    var errorDescription: String? {
        switch self {
        case .emptySignature: "Draw a signature before continuing."
        case .invalidPlacement: "The signature could not be placed on this page."
        case .invalidDocument: "The PDF could not be opened."
        case .protectedDocument: "This PDF does not allow annotations."
        case .exportFailed: "The signed PDF could not be created."
        }
    }
}
