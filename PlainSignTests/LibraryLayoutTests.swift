import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import PlainSign

@Test func launchScreenEnablesFullDeviceSize() {
    #expect(Bundle.main.object(forInfoDictionaryKey: "UILaunchScreen") is [String: Any])
}

@Test(arguments: [320.0, 346.0, 440.0, 620.0, 768.0])
func libraryMeasurementsFollowMockupWidth(width: CGFloat) {
    let layout = LibraryLayout(width: width)
    let referenceWidth = min(width, 620)
    #expect(abs(layout.size(21) / referenceWidth - 21.0 / 346.0) < 0.0001)
    #expect(abs(layout.size(48) / referenceWidth - 48.0 / 346.0) < 0.0001)
    #expect(abs(layout.size(28) / referenceWidth - 28.0 / 346.0) < 0.0001)
}

@MainActor
@Test(arguments: [DynamicTypeSize.large, .accessibility3])
func emptyLibraryAdaptsToTextSize(textSize: DynamicTypeSize) async throws {
    let container = try ModelContainer(
        for: DocumentRecord.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let host = UIHostingController(rootView: LibraryView().modelContainer(container).environment(\.dynamicTypeSize, textSize))
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 440))
    window.rootViewController = host
    window.isHidden = false
    defer { window.isHidden = true }

    try await Task.sleep(for: .seconds(1))
    window.layoutIfNeeded()

    func scrollViews(in view: UIView) -> [UIScrollView] {
        let current = (view as? UIScrollView).map { [$0] } ?? []
        return current + view.subviews.flatMap { scrollViews(in: $0) }
    }

    let scroll = try #require(scrollViews(in: window).max { $0.bounds.height < $1.bounds.height })
    #expect(scroll.bounds.height > 0 && scroll.bounds.height <= 440)
    #expect(scroll.contentSize.height > 300)
    #expect(scroll.contentSize.width <= scroll.bounds.width + 1)
    if textSize == .large {
        #expect(scroll.contentSize.height <= scroll.bounds.height)
    } else {
        #expect(scroll.contentSize.height > scroll.bounds.height)
    }
}
