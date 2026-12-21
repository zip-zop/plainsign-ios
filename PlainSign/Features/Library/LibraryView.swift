import AVFoundation
import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import VisionKit

enum AppAppearance: String {
    case system, light, dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    func toggled(systemScheme: ColorScheme) -> AppAppearance {
        (colorScheme ?? systemScheme) == .dark ? .light : .dark
    }
}

struct LibraryLayout {
    let scale: CGFloat

    init(width: CGFloat) {
        scale = min(width, 620) / 346
    }

    func size(_ value: CGFloat) -> CGFloat {
        value * scale
    }
}

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearance") private var appearance = AppAppearance.system
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Query(sort: \DocumentRecord.createdAt, order: .reverse) private var documents: [DocumentRecord]
    @State private var importing = false
    @State private var scanning = false
    @State private var pendingScan: Result<VNDocumentCameraScan, Error>?
    @State private var scannerMessage: String?
    @State private var scanTask: Task<Void, Never>?
    @State private var scannedPages = 0
    @State private var totalScanPages = 0
    @State private var error: String?

    private var effectiveColorScheme: ColorScheme {
        appearance.colorScheme ?? colorScheme
    }

    private var accent: Color {
        effectiveColorScheme == .dark
            ? Color(red: 0.706, green: 0.796, blue: 0.902)
            : Color(red: 0.14, green: 0.25, blue: 0.4)
    }

    private var accentForeground: Color {
        effectiveColorScheme == .dark ? Color(red: 0.082, green: 0.149, blue: 0.220) : .white
    }

    private var background: Color {
        effectiveColorScheme == .dark
            ? Color(red: 0.063, green: 0.098, blue: 0.137)
            : Color(red: 0.961, green: 0.969, blue: 0.980)
    }

    private var surface: Color {
        effectiveColorScheme == .dark
            ? Color(red: 0.106, green: 0.157, blue: 0.208)
            : .white
    }

    private var primaryText: Color {
        effectiveColorScheme == .dark
            ? Color(red: 0.937, green: 0.961, blue: 0.980)
            : Color(red: 0.098, green: 0.169, blue: 0.251)
    }

    private var secondaryText: Color {
        effectiveColorScheme == .dark
            ? Color(red: 0.643, green: 0.702, blue: 0.757)
            : Color(red: 0.427, green: 0.498, blue: 0.569)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let layout = LibraryLayout(width: geometry.size.width)
                ScrollView {
                    libraryContent(layout)
                        .padding(.horizontal, layout.size(21))
                        .padding(.top, layout.size(15))
                        .padding(.bottom, layout.size(20))
                        .frame(maxWidth: 620, alignment: .leading)
                        .frame(minHeight: geometry.size.height, alignment: .top)
                        .frame(maxWidth: .infinity)
                }
                .background(background)
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .tint(accent)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    try ingest(Data(contentsOf: url), name: url.lastPathComponent)
                } catch { self.error = error.localizedDescription }
            }
            .sheet(isPresented: $scanning, onDismiss: handleScanDismissal) {
                ScannerView { result in
                    pendingScan = result
                    scanning = false
                } cancel: { scanning = false }
            }
            .overlay {
                if scanTask != nil {
                    ZStack {
                        Color.black.opacity(0.25).ignoresSafeArea()
                        VStack(spacing: 16) {
                            Text("Preparing scanned document")
                                .font(.headline)
                            ProgressView(value: Double(scannedPages), total: Double(max(1, totalScanPages)))
                            Text("\(scannedPages) of \(totalScanPages) pages")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Button("Cancel") { scanTask?.cancel() }
                        }
                        .padding(24)
                        .frame(maxWidth: 320)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .padding()
                    }
                    .accessibilityAddTraits(.isModal)
                }
            }
            .alert("Scanner unavailable", isPresented: Binding(get: { scannerMessage != nil }, set: { if !$0 { scannerMessage = nil } })) {
                Button("OK") { scannerMessage = nil }
            } message: {
                Text(scannerMessage ?? "")
            }
            .alert("Document error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
        }
        .preferredColorScheme(appearance.colorScheme)
    }

    private func libraryContent(_ layout: LibraryLayout) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: layout.size(10)) {
                    libraryTitle(layout)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    headerActions(layout)
                }
                VStack(alignment: .leading, spacing: layout.size(4)) {
                    libraryTitle(layout)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        headerActions(layout)
                    }
                }
            }
            .padding(.bottom, layout.size(20))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: layout.size(9)) { importButton(layout); scanButton(layout) }
                VStack(spacing: layout.size(9)) { importButton(layout); scanButton(layout) }
            }
            .padding(.bottom, layout.size(26))

            Text("Recent documents")
                .font(.system(size: layout.size(12) * textScale, weight: .semibold))
                .foregroundStyle(secondaryText)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, layout.size(12))

            if documents.isEmpty {
                Spacer(minLength: 0)
                emptyLibrary(layout)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(documents) { document in
                        NavigationLink {
                            DocumentPreview(id: document.id)
                        } label: {
                            documentRow(document, layout: layout)
                        }
                        .buttonStyle(.plain)

                        if document.id != documents.last?.id {
                            Divider()
                        }
                    }
                }
            }

            Spacer(minLength: layout.size(23))
            Label("Stored on this device. Device backups may include documents.", systemImage: "lock")
                .font(.system(size: layout.size(11) * textScale))
                .foregroundStyle(secondaryText)
        }
        .foregroundStyle(primaryText)
    }

    private func libraryTitle(_ layout: LibraryLayout) -> some View {
        Text("Documents")
            .font(.system(size: layout.size(26) * textScale, weight: .bold))
            .tracking(-layout.size(0.7))
            .accessibilityAddTraits(.isHeader)
    }

    private func headerActions(_ layout: LibraryLayout) -> some View {
        HStack(spacing: layout.size(10)) {
            Text("PlainSign")
                .font(.system(size: layout.size(11) * textScale, weight: .semibold))
                .foregroundStyle(secondaryText)
                .fixedSize()
            Button {
                appearance = appearance.toggled(systemScheme: colorScheme)
            } label: {
                Image(systemName: effectiveColorScheme == .dark ? "sun.max" : "moon")
                    .font(.system(size: layout.size(18) * textScale, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(minWidth: max(44, layout.size(40)), minHeight: max(44, layout.size(40)))
                    .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: layout.size(12)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(effectiveColorScheme == .dark ? "Switch to light mode" : "Switch to dark mode")
        }
    }

    private func importButton(_ layout: LibraryLayout) -> some View {
        Button { importing = true } label: {
            Label("Import PDF", systemImage: "plus")
                .font(.system(size: layout.size(13) * textScale, weight: .semibold))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, layout.size(12))
                .padding(.vertical, layout.size(10))
                .frame(maxWidth: .infinity, minHeight: max(44, layout.size(48)))
                .foregroundStyle(accentForeground)
                .background(accent, in: RoundedRectangle(cornerRadius: layout.size(12)))
        }
        .buttonStyle(.plain)
    }

    private func scanButton(_ layout: LibraryLayout) -> some View {
        Button {
            if !ScannerView.isSupported {
                scannerMessage = "Scanning requires a supported physical iPhone or iPad. You can still import a PDF."
            } else if AVCaptureDevice.authorizationStatus(for: .video) == .denied {
                scannerMessage = "Camera access is off. Enable it for PlainSign in Settings to scan documents."
            } else if AVCaptureDevice.authorizationStatus(for: .video) == .restricted {
                scannerMessage = "Camera access is restricted on this device."
            } else {
                scanning = true
            }
        } label: {
            Label("Scan", systemImage: "doc.viewfinder")
                .font(.system(size: layout.size(13) * textScale, weight: .semibold))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, layout.size(12))
                .padding(.vertical, layout.size(10))
                .frame(maxWidth: .infinity, minHeight: max(44, layout.size(48)))
                .foregroundStyle(accent)
                .background(surface, in: RoundedRectangle(cornerRadius: layout.size(12)))
                .overlay {
                    RoundedRectangle(cornerRadius: layout.size(12))
                        .strokeBorder(Color(uiColor: .separator).opacity(0.35))
                }
        }
        .buttonStyle(.plain)
        .accessibilityHint(ScannerView.isSupported ? "Scan a paper document." : "Document scanning is not available on this device.")
    }

    private func emptyLibrary(_ layout: LibraryLayout) -> some View {
        VStack(spacing: layout.size(6)) {
            Image(systemName: "doc")
                .font(.system(size: layout.size(20) * textScale))
                .foregroundStyle(accent)
                .frame(width: layout.size(42), height: layout.size(42))
                .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: layout.size(13)))
                .accessibilityHidden(true)
                .padding(.bottom, layout.size(6))
            Text("No documents yet")
                .font(.system(size: layout.size(15) * textScale, weight: .bold))
            Text("Import a PDF or scan a paper document to begin.")
                .font(.system(size: layout.size(12) * textScale))
                .foregroundStyle(secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: layout.size(225) * textScale)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, layout.size(23))
        .padding(.horizontal, layout.size(15))
        .background(surface, in: RoundedRectangle(cornerRadius: layout.size(15)))
    }

    private func documentRow(_ document: DocumentRecord, layout: LibraryLayout) -> some View {
        HStack(spacing: layout.size(12)) {
            Image(systemName: "doc.text")
                .font(.system(size: layout.size(20) * textScale))
                .foregroundStyle(accent)
                .frame(width: layout.size(38), height: layout.size(44))
                .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: layout.size(9)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: layout.size(5)) {
                Text(document.name)
                    .font(.system(size: layout.size(13) * textScale, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(document.createdAt, format: .dateTime.year().month(.abbreviated).day())
                    .font(.system(size: layout.size(11) * textScale))
                    .foregroundStyle(secondaryText)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: layout.size(11) * textScale, weight: .semibold))
                .foregroundStyle(secondaryText)
                .accessibilityHidden(true)
        }
        .padding(.vertical, layout.size(12))
        .contentShape(Rectangle())
    }

    private func ingest(_ data: Data, name: String) throws {
        let record = try DocumentStore.save(data, name: name)
        try insert(record)
    }

    private func insert(_ record: DocumentRecord) throws {
        context.insert(record)
        do { try context.save() } catch {
            context.rollback()
            try DocumentStore.cleanupAfterFailedSave(at: DocumentStore.url(for: record.id), underlying: error)
            throw error
        }
    }

    private func processScan(_ scan: VNDocumentCameraScan) {
        scannedPages = 0
        totalScanPages = scan.pageCount
        scanTask = Task {
            do {
                let file = try await ScanPDFRenderer.render(pageCount: scan.pageCount) { index in
                    try ScanPage(image: scan.imageOfPage(at: index))
                } progress: { completed, _ in
                    scannedPages = completed
                }
                let worker = Task.detached(priority: .userInitiated) { try DocumentStore.prepareScan(file) }
                let prepared = try await withTaskCancellationHandler {
                    try await worker.value
                } onCancel: {
                    worker.cancel()
                }
                do {
                    try Task.checkCancellation()
                } catch {
                    try DocumentStore.cleanupAfterFailedSave(at: DocumentStore.url(for: prepared.id), underlying: error)
                    throw error
                }
                try insert(DocumentRecord(id: prepared.id, name: "Scanned document.pdf",
                                          originalHash: prepared.originalHash))
            } catch is CancellationError {
            } catch {
                self.error = error.localizedDescription
            }
            scanTask = nil
        }
    }

    private func handleScanDismissal() {
        guard let result = pendingScan else { return }
        pendingScan = nil
        do { processScan(try result.get()) }
        catch { self.error = error.localizedDescription }
    }
}
