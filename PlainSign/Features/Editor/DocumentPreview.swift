import OSLog
import PDFKit
import SwiftUI
import UIKit

struct DocumentPreview: View {
    let id: UUID
    @State private var original: Data?
    @State private var document: PDFDocument?
    @State private var signature: CapturedSignature?
    @State private var placement: SignaturePlacement?
    @State private var widthFraction = 0.35
    @State private var showingSignature = false
    @State private var confirmingShare = false
    @State private var shareFile: TemporarySignedPDF?
    @State private var exportTask: Task<Void, Never>?
    @State private var isExporting = false
    @State private var loading = true
    @State private var error: String?
    @State private var suggestions: [SignatureSuggestion] = []
    @State private var findingSuggestions = false
    @AppStorage("showSignatureSuggestions") private var showSuggestions = true
    @AppStorage("signatureSuggestionColor") private var suggestionColorHex = "FFD43B"

    private let logger = Logger(subsystem: "com.example.plainsign", category: "Signing")

    var body: some View {
        Group {
            if let document {
                SigningPDFView(document: document, signature: signature, placement: $placement,
                               widthFraction: widthFraction, suggestions: showSuggestions ? suggestions : [],
                               suggestionColor: suggestionColor, onError: report)
                    .allowsHitTesting(!isExporting)
                    .safeAreaInset(edge: .top, spacing: 0) {
                        signingToolbar
                    }
                    .safeAreaInset(edge: .bottom) {
                        if signature != nil { signingControls }
                    }
            } else if loading {
                ProgressView("Opening PDF…")
            } else {
                ContentUnavailableView("Unable to open document", systemImage: "doc",
                                       description: Text("Return to the library and try again."))
            }
        }
        .navigationTitle("Document")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await loadDocument() }
        .task(id: signature != nil && showSuggestions) { await findSuggestions() }
        .onDisappear { exportTask?.cancel() }
        .sheet(isPresented: $showingSignature) {
            SignatureCaptureView { captured in
                signature = captured
                placement = nil
                widthFraction = 0.35
            }
        }
        .sheet(item: $shareFile) { file in
            ShareSignedPDF(file: file) { shareError in
                do {
                    try file.remove()
                } catch {
                    report(shareError.map { CleanupFailure(underlying: $0, cleanup: error) } ?? error)
                    return
                }
                if let shareError { report(shareError) }
            }
        }
        .alert("Share signed copy?", isPresented: $confirmingShare) {
            Button("Share copy") { prepareShare() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your original stays unchanged. This adds a visible signature, not a certificate-based digital signature.")
        }
        .alert("Document error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }

    private var signingToolbar: some View {
        HStack(spacing: 12) {
            Text("Fill & Sign")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Button {
                beginSignatureCapture()
            } label: {
                Label(signature == nil ? "Signature" : "Redraw", systemImage: "signature")
            }
            .disabled(isExporting)

            Menu {
                Toggle("Highlight signature areas", isOn: $showSuggestions)
                Picker("Highlight color", selection: $suggestionColorHex) {
                    Text("Yellow").tag("FFD43B")
                    Text("Blue").tag("69B5FF")
                    Text("Green").tag("69D99A")
                    Text("Pink").tag("FF8FBB")
                    Text("Purple").tag("C9A0FF")
                }
                .disabled(!showSuggestions)
            } label: {
                Label("Signature highlights", systemImage: "highlighter")
                    .labelStyle(.iconOnly)
            }
            .accessibilityLabel("Signature highlights")
            .disabled(isExporting)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.quaternary)
                .frame(height: 0.5)
        }
    }

    private var signingControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(placementInstruction)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if placement != nil {
                HStack {
                    Text("Size")
                    Slider(value: $widthFraction, in: 0.1...0.8)
                        .accessibilityLabel("Signature size")
                    Button("Remove") { placement = nil }
                }
                .disabled(isExporting)
                Button {
                    confirmingShare = true
                } label: {
                    if isExporting {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Label("Share signed copy", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isExporting)
            }
        }
        .padding()
        .background(.bar)
    }

    private func beginSignatureCapture() {
        guard document?.allowsCommenting == true else {
            report(SigningError.protectedDocument)
            return
        }
        showingSignature = true
    }

    private var placementInstruction: String {
        if placement != nil { return "Drag your signature or tap another location to move it." }
        if findingSuggestions { return "Looking for signature areas. You can also tap anywhere." }
        if showSuggestions && !suggestions.isEmpty { return "Tap a highlighted area or anywhere on the page." }
        return "Tap a page to place your signature."
    }

    private var suggestionColor: UIColor {
        let value = UInt32(suggestionColorHex, radix: 16) ?? 0xFFD43B
        return UIColor(red: CGFloat((value >> 16) & 255) / 255,
                       green: CGFloat((value >> 8) & 255) / 255,
                       blue: CGFloat(value & 255) / 255, alpha: 1)
    }

    private func findSuggestions() async {
        guard signature != nil, showSuggestions, let original else {
            suggestions = []
            findingSuggestions = false
            return
        }
        suggestions = []
        findingSuggestions = true
        let worker = Task.detached(priority: .userInitiated) { try SignatureSuggestions.find(in: original) }
        do {
            let found = try await withTaskCancellationHandler {
                try await worker.value
            } onCancel: {
                worker.cancel()
            }
            try Task.checkCancellation()
            suggestions = found
            findingSuggestions = false
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            findingSuggestions = false
            report(error)
        }
    }

    private func loadDocument() async {
        do {
            let url = try DocumentStore.url(for: id)
            let bytes = try await Task.detached(priority: .userInitiated) { try Data(contentsOf: url) }.value
            try Task.checkCancellation()
            guard let pdf = PDFDocument(data: bytes), !pdf.isLocked, pdf.pageCount > 0 else {
                throw SigningError.invalidDocument
            }
            original = bytes
            document = pdf
        } catch is CancellationError {
            return
        } catch {
            report(error)
        }
        loading = false
    }

    private func prepareShare() {
        guard let original, let signature, let placement else { return }
        isExporting = true
        let fraction = widthFraction
        let worker = Task.detached(priority: .userInitiated) {
            try SignatureExporter.prepareShare(original: original, signature: signature,
                                               placement: placement, widthFraction: fraction)
        }
        exportTask = Task {
            do {
                let file = try await withTaskCancellationHandler {
                    try await worker.value
                } onCancel: {
                    worker.cancel()
                }
                if Task.isCancelled {
                    try file.remove()
                } else {
                    shareFile = file
                }
            } catch is CancellationError {
            } catch {
                report(error)
            }
            isExporting = false
            exportTask = nil
        }
    }

    private func report(_ error: Error) {
        logger.error("Signing operation failed: \(error.localizedDescription, privacy: .private)")
        self.error = error.localizedDescription
    }
}

private struct ShareSignedPDF: UIViewControllerRepresentable {
    let file: TemporarySignedPDF
    let completion: (Error?) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [file.url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, error in
            completion(error)
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
