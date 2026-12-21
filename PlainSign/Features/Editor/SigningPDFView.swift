import PDFKit
import SwiftUI
import UIKit

struct SigningPDFView: UIViewRepresentable {
    let document: PDFDocument
    let signature: CapturedSignature?
    @Binding var placement: SignaturePlacement?
    let widthFraction: CGFloat
    let suggestions: [SignatureSuggestion]
    let suggestionColor: UIColor
    let onError: (Error) -> Void

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayBox = .cropBox
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = document
        context.coordinator.configure(view)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.updatePreview(in: view)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: SigningPDFView
        private weak var view: PDFView?
        private var preview: PDFAnnotation?
        private var highlights: [PDFAnnotation] = []
        private var renderedSuggestions: [SignatureSuggestion] = []
        private var renderedColor: UIColor?
        private var dragStart: CGPoint?
        private var scrollViewsWithPriority = Set<ObjectIdentifier>()
        private lazy var drag = UIPanGestureRecognizer(target: self, action: #selector(dragSignature(_:)))

        init(parent: SigningPDFView) {
            self.parent = parent
        }

        func configure(_ view: PDFView) {
            self.view = view
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapPage(_:)))
            tap.cancelsTouchesInView = false
            view.addGestureRecognizer(tap)
            drag.delegate = self
            view.addGestureRecognizer(drag)
        }

        func updatePreview(in view: PDFView) {
            if let preview { preview.page?.removeAnnotation(preview) }
            preview = nil
            updateHighlights()
            configureScrollPriority(in: view)
            guard let signature = parent.signature, let placement = parent.placement,
                  placement.pageIndex >= 0, placement.pageIndex < parent.document.pageCount,
                  let page = parent.document.page(at: placement.pageIndex) else { return }
            do {
                let annotation = try SignatureExporter.annotation(signature: signature, placement: placement,
                                                                   page: page, widthFraction: parent.widthFraction)
                page.addAnnotation(annotation)
                preview = annotation
            } catch {
                Task { @MainActor in
                    self.parent.placement = nil
                    self.parent.onError(error)
                }
            }
        }

        private func updateHighlights() {
            guard parent.suggestions != renderedSuggestions || parent.suggestionColor != renderedColor else { return }
            for highlight in highlights { highlight.page?.removeAnnotation(highlight) }
            highlights.removeAll()
            renderedSuggestions = parent.suggestions
            renderedColor = parent.suggestionColor
            for suggestion in parent.suggestions {
                guard suggestion.pageIndex >= 0, suggestion.pageIndex < parent.document.pageCount,
                      let page = parent.document.page(at: suggestion.pageIndex) else { continue }
                let highlight = PDFAnnotation(bounds: suggestion.bounds, forType: .square, withProperties: nil)
                highlight.color = .clear
                highlight.interiorColor = parent.suggestionColor.withAlphaComponent(0.3)
                highlight.shouldPrint = false
                page.addAnnotation(highlight)
                highlights.append(highlight)
            }
        }

        private func configureScrollPriority(in view: UIView) {
            if let scroll = view as? UIScrollView,
               scrollViewsWithPriority.insert(ObjectIdentifier(scroll)).inserted {
                scroll.panGestureRecognizer.require(toFail: drag)
            }
            for child in view.subviews { configureScrollPriority(in: child) }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard gestureRecognizer === drag, let view, let annotation = preview,
                  let page = annotation.page else { return false }
            return view.convert(annotation.bounds, from: page).insetBy(dx: -20, dy: -20)
                .contains(gestureRecognizer.location(in: view))
        }

        @objc private func tapPage(_ gesture: UITapGestureRecognizer) {
            guard let view, parent.signature != nil,
                  let page = view.page(for: gesture.location(in: view), nearest: false) else { return }
            place(at: gesture.location(in: view), on: page, in: view)
        }

        @objc private func dragSignature(_ gesture: UIPanGestureRecognizer) {
            guard let view, let placement = parent.placement,
                  let page = parent.document.page(at: placement.pageIndex) else { return }
            switch gesture.state {
            case .began:
                if let annotation = preview {
                    let rect = view.convert(annotation.bounds, from: page)
                    dragStart = CGPoint(x: rect.midX, y: rect.midY)
                }
            case .changed:
                guard let start = dragStart else { return }
                let translation = gesture.translation(in: view)
                place(at: CGPoint(x: start.x + translation.x, y: start.y + translation.y), on: page, in: view)
            case .ended, .cancelled, .failed:
                dragStart = nil
            default:
                break
            }
        }

        private func place(at point: CGPoint, on page: PDFPage, in view: PDFView) {
            let index = parent.document.index(for: page)
            guard index >= 0, index < parent.document.pageCount else { return }
            let center = view.convert(point, to: page)
            let x = view.convert(CGPoint(x: point.x + 1, y: point.y), to: page)
            let y = view.convert(CGPoint(x: point.x, y: point.y + 1), to: page)
            let rightLength = hypot(x.x - center.x, x.y - center.y)
            let downLength = hypot(y.x - center.x, y.y - center.y)
            guard rightLength > 0, downLength > 0, rightLength.isFinite, downLength.isFinite else {
                parent.onError(SigningError.invalidPlacement)
                return
            }
            parent.placement = SignaturePlacement(
                pageIndex: index,
                center: center,
                right: CGVector(dx: (x.x - center.x) / rightLength, dy: (x.y - center.y) / rightLength),
                down: CGVector(dx: (y.x - center.x) / downLength, dy: (y.y - center.y) / downLength)
            )
        }
    }
}
