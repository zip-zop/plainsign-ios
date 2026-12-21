import PencilKit
import SwiftUI

struct SignatureCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var canvas = PKCanvasView()
    @State private var hasSignature = false
    @State private var error: String?
    let onSave: (CapturedSignature) -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Draw your signature using your finger or Apple Pencil.")
                    .foregroundStyle(.secondary)
                SignatureCanvas(canvas: canvas, hasSignature: $hasSignature)
                    .frame(minHeight: 180, maxHeight: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.3)))
                    .accessibilityLabel("Signature drawing area")
                Button("Clear") {
                    canvas.drawing = PKDrawing()
                    hasSignature = false
                }
                .disabled(!hasSignature)
                Spacer()
            }
            .padding()
            .navigationTitle("Draw signature")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use signature") {
                        do {
                            onSave(try CapturedSignature(drawing: canvas.drawing))
                            dismiss()
                        } catch {
                            self.error = error.localizedDescription
                        }
                    }
                    .disabled(!hasSignature)
                }
            }
            .alert("Signature error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
}
