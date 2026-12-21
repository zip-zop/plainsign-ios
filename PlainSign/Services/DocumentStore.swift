import Foundation
import CryptoKit
import PDFKit

enum DocumentStore {
    enum Failure: LocalizedError {
        case invalidPDF

        var errorDescription: String? { "The PDF is invalid, locked, or contains no pages." }
    }
    struct PreparedDocument: Sendable {
        let id: UUID
        let originalHash: String
    }

    static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    static func url(for id: UUID) throws -> URL {
        let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root.appendingPathComponent(id.uuidString).appendingPathExtension("pdf")
    }
    static func prepare(_ data: Data) throws -> PreparedDocument {
        try Task.checkCancellation()
        guard let pdf = PDFDocument(data: data), !pdf.isLocked, pdf.pageCount > 0 else { throw Failure.invalidPDF }
        let id = UUID()
        let hash = digest(data)
        try Task.checkCancellation()
        try data.write(to: url(for: id), options: [.atomic, .completeFileProtection])
        return PreparedDocument(id: id, originalHash: hash)
    }

    static func prepareScan(_ scan: TemporaryScannedPDF) throws -> PreparedDocument {
        let result = Result { try copyScannedPDF(from: scan.url) }
        do {
            try scan.remove()
        } catch {
            switch result {
            case .success(let prepared):
                try cleanupAfterFailedSave(at: url(for: prepared.id), underlying: error)
                throw error
            case .failure(let initialError):
                throw CleanupFailure(underlying: initialError, cleanup: error)
            }
        }
        return try result.get()
    }

    private static func copyScannedPDF(from source: URL) throws -> PreparedDocument {
        try Task.checkCancellation()
        guard let pdf = PDFDocument(url: source), !pdf.isLocked, pdf.pageCount > 0 else { throw Failure.invalidPDF }
        let id = UUID()
        let destination = try url(for: id)
        let partial = destination.deletingLastPathComponent().appendingPathComponent(".\(id.uuidString).partial")
        var partialExists = false
        do {
            try Data().write(to: partial, options: [.atomic, .completeFileProtection])
            partialExists = true
            guard let input = InputStream(url: source), let output = OutputStream(url: partial, append: false) else {
                throw ScanError.storageFailed
            }
            input.open()
            output.open()
            defer {
                input.close()
                output.close()
            }
            var hasher = SHA256()
            var buffer = [UInt8](repeating: 0, count: 1024 * 1024)
            while true {
                try Task.checkCancellation()
                let count = input.read(&buffer, maxLength: buffer.count)
                guard count >= 0 else { throw input.streamError ?? ScanError.storageFailed }
                if count == 0 { break }
                hasher.update(data: Data(buffer[0..<count]))
                var written = 0
                while written < count {
                    try Task.checkCancellation()
                    let length = try buffer.withUnsafeBufferPointer { pointer in
                        guard let base = pointer.baseAddress else { throw ScanError.storageFailed }
                        return output.write(base.advanced(by: written), maxLength: count - written)
                    }
                    guard length > 0 else { throw output.streamError ?? ScanError.storageFailed }
                    written += length
                }
            }
            output.close()
            input.close()
            try Task.checkCancellation()
            try FileManager.default.moveItem(at: partial, to: destination)
            partialExists = false
            return PreparedDocument(id: id, originalHash: hasher.finalize().map { String(format: "%02x", $0) }.joined())
        } catch {
            if partialExists {
                try cleanupAfterFailedSave(at: partial, underlying: error)
            }
            throw error
        }
    }

    @MainActor static func save(_ data: Data, name: String) throws -> DocumentRecord {
        let prepared = try prepare(data)
        return DocumentRecord(id: prepared.id, name: name, originalHash: prepared.originalHash)
    }

    static func cleanupAfterFailedSave(at url: URL, underlying: Error) throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            throw DocumentCleanupFailure(underlying: underlying, cleanup: error)
        }
    }
}

struct DocumentCleanupFailure: LocalizedError {
    let underlying: Error
    let cleanup: Error

    var errorDescription: String? {
        "\(underlying.localizedDescription) The stored document could not be removed: \(cleanup.localizedDescription)"
    }
}
