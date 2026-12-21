import Foundation

struct TemporarySignedPDF: Identifiable, Sendable {
    let id: UUID
    let directory: URL
    let url: URL

    static func create(data: Data, in root: URL = FileManager.default.temporaryDirectory) throws -> TemporarySignedPDF {
        let id = UUID()
        let directory = root.appendingPathComponent("PlainSign-\(id.uuidString)", isDirectory: true)
        let url = directory.appendingPathComponent("Signed document.pdf")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                attributes: [.protectionKey: FileProtectionType.complete])
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return TemporarySignedPDF(id: id, directory: directory, url: url)
        } catch {
            do {
                try FileManager.default.removeItem(at: directory)
            } catch let cleanupError {
                throw CleanupFailure(underlying: error, cleanup: cleanupError)
            }
            throw error
        }
    }

    func remove() throws {
        try FileManager.default.removeItem(at: directory)
    }
}

struct CleanupFailure: LocalizedError {
    let underlying: Error
    let cleanup: Error

    var errorDescription: String? {
        "\(underlying.localizedDescription) Temporary-file cleanup also failed: \(cleanup.localizedDescription)"
    }
}
