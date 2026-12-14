import SwiftUI

struct IsHomeTabSelectedKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

struct HasSharedSkyBackgroundKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var isHomeTabSelected: Bool {
        get { self[IsHomeTabSelectedKey.self] }
        set { self[IsHomeTabSelectedKey.self] = newValue }
    }

    var hasSharedSkyBackground: Bool {
        get { self[HasSharedSkyBackgroundKey.self] }
        set { self[HasSharedSkyBackgroundKey.self] = newValue }
    }
}
