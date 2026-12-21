import SwiftUI
import VisionKit
import UIKit

struct ScannerView: UIViewControllerRepresentable {
    static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        VNDocumentCameraViewController.isSupported
        #endif
    }
    let completion: (Result<VNDocumentCameraScan, Error>) -> Void
    let cancel: () -> Void
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    // VisionKit's delegate predates concurrency annotations; its UI callbacks run on the main thread.
    @MainActor final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        let parent: ScannerView
        private var finished = false
        init(_ parent: ScannerView) { self.parent = parent }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            guard !finished else { return }
            finished = true
            parent.cancel()
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            guard !finished else { return }
            finished = true
            parent.completion(.failure(error))
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            guard !finished else { return }
            finished = true
            parent.completion(.success(scan))
        }
    }
}
