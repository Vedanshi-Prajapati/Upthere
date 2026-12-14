import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    private let locationService: LocationService
    @State private var showLocationPermission = false

    var condition: String?
    var symbolName: String?

    init(
        viewModel: SettingsViewModel? = nil,
        locationService: LocationService? = nil,
        condition: String? = nil,
        symbolName: String? = nil
    ) {
        let vm = viewModel ?? SettingsViewModel(locationService: locationService)
        self.viewModel = vm
        self.locationService = locationService ?? vm.locationService
        self.condition = condition
        self.symbolName = symbolName
    }

    var body: some View {
        NavigationStack {
            ZStack {
                WeatherBackgroundView(condition: condition, symbolName: symbolName, isPaused: true)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: AppTheme.sectionGap) {
                        // Header
                        header

                        // 1. Weather Units
                        weatherUnitsSection

                        // 2. Notifications
                        notificationsSection

                        // 3. Spotlight
                        spotlightSection

                        // 4. Location
                        locationSection

                        // 5. About
                        aboutSection
                    }
                    .padding(.horizontal, AppTheme.screenHorizontalMargin)
                    .padding(.top, AppTheme.spacingSmall)
                }
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .contentMargins(.bottom, AppTheme.tabBarClearance, for: .scrollContent)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .fullScreenCover(isPresented: $showLocationPermission) {
                LocationPermissionView(
                    onAllow: {
                        showLocationPermission = false
                        locationService.requestAuthorization()
                    },
                    onSearchInstead: {
                        showLocationPermission = false
                    }
                )
            }
        }
        .task {
            await viewModel.checkNotificationStatus()
        }
    }

    // MARK: - Header
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Settings")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("Units, alerts, and location preferences.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 2)
    }

    // MARK: - 1. Weather Units
    private var weatherUnitsSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
            sectionHeader("Weather")

            groupedCard {
                NavigationLink {
                    UnitPickerView(
                        title: "Temperature unit",
                        options: TemperatureUnit.allCases.map { $0.rawValue },
                        selected: viewModel.temperatureUnit.rawValue,
                        condition: condition,
                        symbolName: symbolName
                    ) { newValue in
                        if let unit = TemperatureUnit(rawValue: newValue) {
                            viewModel.temperatureUnit = unit
                        }
                    }
                } label: {
                    settingsNavigationRow(
                        icon: "thermometer.medium",
                        color: .orange,
                        title: "Temperature unit",
                        value: viewModel.temperatureUnit.shortLabel
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_temp_unit_row")

                insetDivider

                NavigationLink {
                    UnitPickerView(
                        title: "Wind speed unit",
                        options: WindSpeedUnit.allCases.map { $0.rawValue },
                        selected: viewModel.windSpeedUnit.rawValue,
                        condition: condition,
                        symbolName: symbolName
                    ) { newValue in
                        if let unit = WindSpeedUnit(rawValue: newValue) {
                            viewModel.windSpeedUnit = unit
                        }
                    }
                } label: {
                    settingsNavigationRow(
                        icon: "wind",
                        color: Color(red: 45/255, green: 175/255, blue: 195/255),
                        title: "Wind speed unit",
                        value: viewModel.windSpeedUnit.rawValue
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_wind_unit_row")

                insetDivider

                NavigationLink {
                    UnitPickerView(
                        title: "Precipitation unit",
                        options: PrecipitationUnit.allCases.map { $0.rawValue },
                        selected: viewModel.precipitationUnit.rawValue,
                        condition: condition,
                        symbolName: symbolName
                    ) { newValue in
                        if let unit = PrecipitationUnit(rawValue: newValue) {
                            viewModel.precipitationUnit = unit
                        }
                    }
                } label: {
                    settingsNavigationRow(
                        icon: "drop.fill",
                        color: Color(red: 0/255, green: 122/255, blue: 255/255),
                        title: "Precipitation unit",
                        value: viewModel.precipitationUnit.rawValue
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_precip_unit_row")
            }
        }
    }

    // MARK: - 2. Notifications
    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
            sectionHeader("Notifications")

            groupedCard {
                Toggle(isOn: Binding(
                    get: { viewModel.rainAlertsEnabled },
                    set: { newValue in
                        Task { @MainActor in
                            await viewModel.setRainAlerts(newValue)
                        }
                    }
                )) {
                    HStack(spacing: AppTheme.cardInnerGap) {
                        iconBadge(icon: "umbrella.fill", color: Color(red: 88/255, green: 86/255, blue: 214/255))
                        Text("Rain alerts")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .frame(minHeight: 36)
                .tint(AppTheme.accent)
                .accessibilityIdentifier("settings_rain_alerts_toggle")

                insetDivider

                Toggle(isOn: Binding(
                    get: { viewModel.severeAlertsEnabled },
                    set: { newValue in
                        Task { @MainActor in
                            await viewModel.setSevereAlerts(newValue)
                        }
                    }
                )) {
                    HStack(spacing: AppTheme.cardInnerGap) {
                        iconBadge(icon: "exclamationmark.triangle.fill", color: Color(red: 255/255, green: 59/255, blue: 48/255))
                        Text("Severe weather alerts")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .frame(minHeight: 36)
                .tint(AppTheme.accent)
                .accessibilityIdentifier("settings_severe_alerts_toggle")
            }

            if viewModel.notificationsDenied {
                WeatherCard(
                    cornerRadius: AppTheme.radiusMedium,
                    padding: AppTheme.cardInnerGap,
                    borderColor: AppTheme.alertAmber.opacity(0.45)
                ) {
                    VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
                        HStack(spacing: AppTheme.cardInnerGap) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AppTheme.alertAmber)
                            Text("Notifications are off in iOS Settings")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString),
                               UIApplication.shared.canOpenURL(url) {
                                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                        .accessibilityIdentifier("settings_open_notifications_settings_button")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    // MARK: - Spotlight
    private var spotlightSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
            sectionHeader("Search")

            groupedCard {
                Toggle(isOn: $viewModel.spotlightEnabled) {
                    HStack(spacing: AppTheme.cardInnerGap) {
                        iconBadge(icon: "magnifyingglass", color: Color(red: 255/255, green: 149/255, blue: 0/255))
                        Text("Show weather in Spotlight")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .frame(minHeight: 36)
                .tint(AppTheme.accent)
                .accessibilityIdentifier("settings_spotlight_toggle")
            }
        }
    }

    // MARK: - 4. Location
    private var locationSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
            sectionHeader("Location")

            groupedCard {
                HStack(spacing: AppTheme.cardInnerGap) {
                    iconBadge(icon: "location.fill", color: Color(red: 0/255, green: 122/255, blue: 255/255))
                    Text("Current location")
                        .font(.body)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(viewModel.currentLocationName)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(minHeight: 36)

                insetDivider

                Button {
                    if locationService.authorizationStatus == .notDetermined {
                        showLocationPermission = true
                    } else if let url = URL(string: UIApplication.openSettingsURLString),
                       UIApplication.shared.canOpenURL(url) {
                        UIApplication.shared.open(url, options: [:], completionHandler: nil)
                    }
                } label: {
                    HStack(spacing: AppTheme.cardInnerGap) {
                        iconBadge(icon: "hand.raised.fill", color: Color(red: 52/255, green: 199/255, blue: 89/255))
                        Text("Location permissions")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer(minLength: 8)
                        Text(viewModel.locationPermission)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                        chevron
                    }
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_location_permissions_button")
            }
        }
    }
}

#if DEBUG
private func makePreviewSettingsView() -> SettingsView {
    let suite = UserDefaults(suiteName: "com.vedanshi.upthereapp.preview") ?? .standard
    let vm = SettingsViewModel(defaults: suite)
    return SettingsView(viewModel: vm)
}

#Preview("Settings") {
    makePreviewSettingsView()
}

#Preview("Settings AX3") {
    makePreviewSettingsView()
        .dynamicTypeSize(.accessibility3)
}
#endif
