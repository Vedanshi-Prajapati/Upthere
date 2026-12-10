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
                    VStack(alignment: .leading, spacing: AppTheme.spacingXXLarge) {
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

                        // 4. About
                        aboutSection
                    }
                    .padding(.horizontal, AppTheme.spacingXLarge)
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
        VStack(alignment: .leading, spacing: AppTheme.spacingXSmall) {
            Text("Settings")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, AppTheme.spacingSmall)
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
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "thermometer.medium", color: .orange)
                        Text("Temperature unit")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(viewModel.temperatureUnit.shortLabel)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                        chevron
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_temp_unit_row")

                divider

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
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "wind", color: Color(red: 45/255, green: 175/255, blue: 195/255))
                        Text("Wind speed unit")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(viewModel.windSpeedUnit.rawValue)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                        chevron
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings_wind_unit_row")

                divider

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
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "drop.fill", color: Color(red: 0/255, green: 122/255, blue: 255/255))
                        Text("Precipitation unit")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(viewModel.precipitationUnit.rawValue)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                        chevron
                    }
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
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "umbrella.fill", color: Color(red: 88/255, green: 86/255, blue: 214/255))
                        Text("Rain alerts")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .tint(AppTheme.accent)
                .accessibilityIdentifier("settings_rain_alerts_toggle")

                divider

                Toggle(isOn: Binding(
                    get: { viewModel.severeAlertsEnabled },
                    set: { newValue in
                        Task { @MainActor in
                            await viewModel.setSevereAlerts(newValue)
                        }
                    }
                )) {
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "exclamationmark.triangle.fill", color: Color(red: 255/255, green: 59/255, blue: 48/255))
                        Text("Severe weather alerts")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .tint(AppTheme.accent)
                .accessibilityIdentifier("settings_severe_alerts_toggle")
            }

            if viewModel.notificationsDenied {
                VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
                    HStack(spacing: AppTheme.spacingMedium) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Notifications are off in iOS Settings")
                            .font(.subheadline)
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
                .padding(AppTheme.spacingMedium)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Spotlight
    private var spotlightSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacingSmall) {
            sectionHeader("Search")

            groupedCard {
                Toggle(isOn: $viewModel.spotlightEnabled) {
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "magnifyingglass", color: Color(red: 255/255, green: 149/255, blue: 0/255))
                        Text("Show weather in Spotlight")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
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
                HStack(spacing: AppTheme.spacingMedium) {
                    iconBadge(icon: "location.fill", color: Color(red: 0/255, green: 122/255, blue: 255/255))
                    Text("Current location")
                        .font(.body)
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(viewModel.currentLocationName)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                divider

                Button {
                    if locationService.authorizationStatus == .notDetermined {
                        showLocationPermission = true
                    } else if let url = URL(string: UIApplication.openSettingsURLString),
                       UIApplication.shared.canOpenURL(url) {
                        UIApplication.shared.open(url, options: [:], completionHandler: nil)
                    }
                } label: {
                    HStack(spacing: AppTheme.spacingMedium) {
                        iconBadge(icon: "hand.raised.fill", color: Color(red: 52/255, green: 199/255, blue: 89/255))
                        Text("Location permissions")
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(viewModel.locationPermission)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                        chevron
                    }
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
