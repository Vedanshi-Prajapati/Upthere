import SwiftUI
import CoreSpotlight
import UIKit

@MainActor
final class UpthereAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            AppContainer.shared.backgroundRefreshManager.register()
        }
        return true
    }
}

@main
struct UpthereApp: App {
    @UIApplicationDelegateAdaptor(UpthereAppDelegate.self) private var appDelegate
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var container = AppContainer.shared
    @State private var showSplash = true

    init() {
        AppGroup.migrateSettingsIfNeeded()
        Self.configureTabBarAppearance()
    }

    private static func configureTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
        appearance.backgroundColor = UIColor(red: 0.05, green: 0.13, blue: 0.24, alpha: 0.56)
        appearance.shadowColor = UIColor.white.withAlphaComponent(0.18)

        let selectedColor = UIColor.white
        let normalColor = UIColor.white.withAlphaComponent(0.60)
        let layouts = [
            appearance.stackedLayoutAppearance,
            appearance.inlineLayoutAppearance,
            appearance.compactInlineLayoutAppearance
        ]
        for layout in layouts {
            layout.normal.iconColor = normalColor
            layout.normal.titleTextAttributes = [.foregroundColor: normalColor]
            layout.selected.iconColor = selectedColor
            layout.selected.titleTextAttributes = [.foregroundColor: selectedColor]
        }

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
        UITabBar.appearance().tintColor = selectedColor
        UITabBar.appearance().unselectedItemTintColor = normalColor
    }

    private var isTesting: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    private var initialTab: AppTab {
        #if DEBUG
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-initialTab"),
           idx + 1 < ProcessInfo.processInfo.arguments.count,
           let tab = AppTab(rawValue: ProcessInfo.processInfo.arguments[idx + 1].lowercased()) {
            return tab
        }
        #endif
        return .home
    }

    private var disableSplash: Bool {
        if isTesting { return true }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-disableSplash") || args.contains("-useMockRepository") {
            return true
        }
        #endif
        return false
    }

    private var showPermission: Bool? {
        if isTesting { return false }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-disablePermission") || args.contains("-useMockRepository") {
            return false
        }
        #endif
        return nil
    }

    private var isInitialStateReady: Bool {
        switch container.homeViewModel.state {
        case .loaded, .error:
            return true
        case .idle, .loading:
            return false
        }
    }

    var body: some Scene {
        WindowGroup {
            if isTesting {
                Color.clear
            } else {
                ZStack {
                    MainTabView(
                        homeViewModel: container.homeViewModel,
                        settingsViewModel: container.settingsViewModel,
                        locationService: container.locationService,
                        locationsManager: container.locationsManager,
                        initialTab: initialTab,
                        showPermission: showPermission
                    )
                        .opacity((showSplash && !disableSplash) ? 0 : 1)

                    if showSplash && !disableSplash {
                        SplashView()
                            .transition(.opacity)
                    }
                }
                .environment(\.weatherFormatter, container.weatherFormatter)
                .environment(container.unitPreferences)
                .preferredColorScheme(.dark)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.5), value: showSplash)
                .task {
                    guard showSplash && !disableSplash else { return }
                    if reduceMotion {
                        showSplash = false
                        return
                    }
                    let deadline = ContinuousClock.now + .milliseconds(600)
                    while showSplash && ContinuousClock.now < deadline {
                        if isInitialStateReady {
                            break
                        }
                        // Genuinely optional: cooperative polling sleep while waiting for initial state
                        try? await Task.sleep(for: .milliseconds(20))
                    }
                    showSplash = false
                }
                .onContinueUserActivity(CSSearchableItemActionType) { userActivity in
                    guard let identifier = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
                          let cityName = SpotlightService.shared.resolveCityName(from: identifier) else {
                        return
                    }
                    if let matched = container.locationsManager.savedLocations.first(where: {
                        $0.cityName.caseInsensitiveCompare(cityName) == .orderedSame
                    }) {
                        container.homeViewModel.selectLocation(matched)
                    } else {
                        let newLoc = SavedLocation(cityName: cityName, regionName: "", condition: "--")
                        container.homeViewModel.selectLocation(newLoc)
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .background {
                        container.backgroundRefreshManager.scheduleNextRefresh()
                    }
                }
            }
        }
    }
}
