import SwiftUI
import Testing
@testable import PlainSign

@Test func appearanceFollowsSystemUntilToggled() {
    #expect(AppAppearance.system.colorScheme == nil)
    #expect(AppAppearance.system.toggled(systemScheme: .light) == .dark)
    #expect(AppAppearance.system.toggled(systemScheme: .dark) == .light)
}

@Test func manualAppearanceTogglesIndependentlyOfSystem() {
    #expect(AppAppearance.dark.toggled(systemScheme: .light) == .light)
    #expect(AppAppearance.light.toggled(systemScheme: .dark) == .dark)
}
