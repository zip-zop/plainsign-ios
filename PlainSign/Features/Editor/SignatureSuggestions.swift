import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import Vision

struct SignatureSuggestion: Equatable, Sendable {
    let pageIndex: Int
    let bounds: CGRect
}

private struct SignatureLabel {
    let bounds: CGRect
    let text: String

    var isUppercase: Bool { text == text.uppercased() && text != text.lowercased() }
}

enum SignatureSuggestions {
    static func find(in data: Data) throws -> [SignatureSuggestion] {
        let labelPattern = try NSRegularExpression(pattern: #"\b(?:signature|signed\s+by|sign\s+here)\b"#,
                                                   options: [.caseInsensitive])
        guard let document = PDFDocument(data: data), !document.isLocked else {
            throw SigningError.invalidDocument
        }
        var suggestions: [SignatureSuggestion] = []
        for index in 0..<document.pageCount {
            try Task.checkCancellation()
            guard let page = document.page(at: index) else { throw SigningError.invalidDocument }
            let crop = page.bounds(for: .cropBox).standardized
            guard crop.minX.isFinite, crop.minY.isFinite, crop.width.isFinite, crop.height.isFinite,
                  crop.width > 0, crop.height > 0 else {
                throw SigningError.invalidDocument
            }
            for annotation in page.annotations where annotation.type == "Widget"
                && annotation.widgetFieldType == .signature && annotation.shouldDisplay {
                let bounds = annotation.bounds.intersection(crop)
                if !bounds.isNull && !bounds.isEmpty {
                    suggestions.append(SignatureSuggestion(pageIndex: index, bounds: bounds))
                }
            }

            var labels = embeddedLabels(on: page, matching: labelPattern)
            let hasText = !(page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if labels.isEmpty && hasText { continue }
            let raster = try PageRaster(page: page, crop: crop)
            if !hasText {
                labels = try recognizedLabels(in: raster.image, crop: crop, rotation: page.rotation, matching: labelPattern)
            }
            for label in labels {
                try Task.checkCancellation()
                let isHeading = label.isUppercase && labels.contains {
                    !$0.isUppercase && $0.bounds.midY < label.bounds.midY
                        && label.bounds.midY - $0.bounds.midY < 140
                        && abs($0.bounds.minX - label.bounds.minX) < 32
                }
                guard !isHeading, let line = try raster.line(near: label.bounds, crop: crop),
                      !(label.isUppercase && line.width > crop.width * 0.7) else { continue }
                let top = line.minY < label.bounds.minY ? min(label.bounds.minY - 2, line.minY + 38) : line.minY + 38
                let bounds = CGRect(x: line.minX, y: line.minY + 2, width: line.width, height: top - line.minY - 2)
                    .intersection(crop)
                guard !bounds.isNull, bounds.height >= 8 else { continue }
                let suggestion = SignatureSuggestion(pageIndex: index, bounds: bounds)
                if !suggestions.contains(where: { $0.pageIndex == index && $0.bounds.intersects(bounds) }) {
                    suggestions.append(suggestion)
                }
            }
        }
        return suggestions
    }

    private static func embeddedLabels(on page: PDFPage, matching labelPattern: NSRegularExpression) -> [SignatureLabel] {
        guard let text = page.string else { return [] }
        return labelPattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            guard let selection = page.selection(for: $0.range), let range = Range($0.range, in: text) else { return nil }
            let bounds = selection.bounds(for: page)
            guard !bounds.isEmpty && !bounds.isNull else { return nil }
            return SignatureLabel(bounds: bounds, text: String(text[range]))
        }
    }

    private static func recognizedLabels(in image: CGImage, crop: CGRect, rotation: Int,
                                         matching labelPattern: NSRegularExpression) throws -> [SignatureLabel] {
        let orientation: CGImagePropertyOrientation = switch rotation {
        case 90: .right
        case 180: .down
        case 270: .left
        default: .up
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image, orientation: orientation).perform([request])
        try Task.checkCancellation()
        var labels: [SignatureLabel] = []
        for observation in request.results ?? [] {
            guard let candidate = observation.topCandidates(1).first else { continue }
            let text = candidate.string
            for match in labelPattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range, in: text),
                      let box = try candidate.boundingBox(for: range)?.boundingBox else { continue }
                let original: CGRect = switch rotation {
                case 90: CGRect(x: 1 - box.maxY, y: box.minX, width: box.height, height: box.width)
                case 180: CGRect(x: 1 - box.maxX, y: 1 - box.maxY, width: box.width, height: box.height)
                case 270: CGRect(x: box.minY, y: 1 - box.maxX, width: box.height, height: box.width)
                default: box
                }
                let bounds = CGRect(x: crop.minX + original.minX * crop.width,
                                    y: crop.minY + original.minY * crop.height,
                                    width: original.width * crop.width, height: original.height * crop.height)
                labels.append(SignatureLabel(bounds: bounds, text: String(text[range])))
            }
        }
        return labels
    }
}

private struct PageRaster {
    let pixels: [UInt8]
    let width: Int
    let height: Int
    let scale: CGFloat
    let image: CGImage
    let threshold: UInt8

    init(page: PDFPage, crop: CGRect) throws {
        guard let pdfPage = page.pageRef else { throw SuggestionError.renderFailed }
        let scale = min(2, 1600 / max(crop.width, crop.height))
        let width = max(1, Int((crop.width * scale).rounded(.up)))
        let height = max(1, Int((crop.height * scale).rounded(.up)))
        var bytes = [UInt8](repeating: 255, count: width * height)
        let rendered: CGImage? = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -crop.minX, y: -crop.minY)
            context.drawPDFPage(pdfPage)
            return context.makeImage()
        }
        guard let rendered else { throw SuggestionError.renderFailed }
        self.scale = scale
        self.width = width
        self.height = height
        image = rendered
        pixels = bytes
        let sample = stride(from: 0, to: bytes.count, by: max(1, bytes.count / 1000)).map { bytes[$0] }.sorted()
        threshold = UInt8(max(50, min(249, Int(sample[sample.count / 2]) - 8)))
    }

    func line(near label: CGRect, crop: CGRect) throws -> CGRect? {
        let maxDistance: CGFloat = 48
        let minRow = max(0, Int((crop.maxY - label.maxY - maxDistance) * scale))
        let maxRow = min(height - 1, Int((crop.maxY - label.minY + maxDistance) * scale))
        guard minRow <= maxRow else { return nil }
        let minLength = max(1, Int(55 * scale))
        let maxOffset = max(32, crop.width * 0.06)
        var best: (rect: CGRect, score: CGFloat)?
        for row in minRow...maxRow {
            if row.isMultiple(of: 32) { try Task.checkCancellation() }
            var start: Int?
            for x in 0...width {
                let dark = x < width && pixels[row * width + x] <= threshold
                if dark && start == nil { start = x }
                if !dark, let first = start {
                    let length = x - first
                    if length >= minLength {
                        let left = crop.minX + CGFloat(first) / scale
                        let y = crop.maxY - (CGFloat(row) + 0.5) / scale
                        let offset = abs(left - label.minX)
                        let distance = max(label.minY - y, y - label.maxY, 0)
                        if offset <= maxOffset && distance <= maxDistance {
                            let rect = CGRect(x: left, y: y, width: CGFloat(length) / scale, height: 0)
                            let score = distance + offset * 0.5
                            if let existing = best {
                                if score < existing.score { best = (rect, score) }
                            } else {
                                best = (rect, score)
                            }
                        }
                    }
                    start = nil
                }
            }
        }
        return best?.rect
    }
}

private enum SuggestionError: LocalizedError {
    case renderFailed

    var errorDescription: String? { "Couldn't inspect this PDF for signature areas." }
}
