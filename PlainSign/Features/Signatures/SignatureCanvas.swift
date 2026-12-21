import SwiftUI
import PencilKit

struct SignatureCanvas: UIViewRepresentable {
    let canvas: PKCanvasView
    @Binding var hasSignature: Bool

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.drawingPolicy = .anyInput
        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvas.backgroundColor = .white
        canvas.isOpaque = true
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(hasSignature: $hasSignature) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        @Binding var hasSignature: Bool

        init(hasSignature: Binding<Bool>) {
            _hasSignature = hasSignature
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            hasSignature = !canvasView.drawing.strokes.isEmpty
        }
    }
}
