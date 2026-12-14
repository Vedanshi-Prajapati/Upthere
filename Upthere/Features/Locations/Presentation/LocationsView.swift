import os
import SwiftUI
import CoreLocation

struct LocationsView: View {
    private let logger = Logger(subsystem: "com.vedanshi.upthereapp", category: "LocationsView")
    @Environment(\.weatherFormatter) private var weatherFormatter
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var searchText = ""
    @State private var showCitySearch = false
    @State private var editMode: EditMode = .inactive
    private let locationsManager: SavedLocationsManager

    @State private var weatherSummaries: [UUID: (temperature: Double, symbolName: String)] = [:]
    @State private var fetchTask: Task<Void, Never>?

    var condition: String?
    var symbolName: String?
    var onSelectLocation: ((SavedLocation) -> Void)?
    private let locationService: LocationService
    private let weatherRepository: any WeatherRepository
    private let cacheManager: WeatherCacheManager
    private let citySearchService: any CitySearching

    init(
        condition: String? = nil,
        symbolName: String? = nil,
        locationsManager: SavedLocationsManager? = nil,
        locationService: LocationService? = nil,
        weatherRepository: (any WeatherRepository)? = nil,
        cacheManager: WeatherCacheManager? = nil,
        citySearchService: (any CitySearching)? = nil,
        onSelectLocation: ((SavedLocation) -> Void)? = nil
    ) {
        self.condition = condition
        self.symbolName = symbolName
        self.locationsManager = locationsManager ?? SavedLocationsManager()
        let loc = locationService ?? LocationService()
        self.locationService = loc
        self.weatherRepository = weatherRepository ?? WeatherKitWeatherRepository(locationService: loc)
        self.cacheManager = cacheManager ?? .shared
        self.citySearchService = citySearchService ?? MapKitCitySearchService()
        self.onSelectLocation = onSelectLocation
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                WeatherBackgroundView(condition: condition, symbolName: symbolName, isPaused: true)

                VStack(spacing: 0) {
                    if let error = locationsManager.saveErrorMessage {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.yellow)
                            Text(error)
                                .font(AppFont.caption)
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Button {
                                locationsManager.saveErrorMessage = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .accessibilityLabel("Dismiss error")
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.red.opacity(0.2))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.red.opacity(0.35), lineWidth: 1)
                                )
                        )
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .animation(.easeInOut, value: locationsManager.saveErrorMessage)
                    }

                    List {
                        ForEach(filteredLocations) { location in
                        LocationRowView(
                            location: location,
                            isSelected: isLocationSelected(location),
                            isHome: locationsManager.homeLocationId == location.id,
                            weatherSummary: weatherSummaries[location.id],
                            onSelect: {
                                onSelectLocation?(location)
                            }
                        )
                        .contextMenu {
                            if location.isCurrentLocation {
                                Button {
                                    locationsManager.setHomeLocation(nil)
                                } label: {
                                    Label("Use Current Location as Home", systemImage: "location.fill")
                                }
                            } else if locationsManager.homeLocationId == location.id {
                                Button {
                                    locationsManager.setHomeLocation(nil)
                                } label: {
                                    Label("Use Current Location as Home", systemImage: "location.fill")
                                }
                            } else {
                                Button {
                                    locationsManager.setHomeLocation(location)
                                } label: {
                                    Label("Set as Home Location", systemImage: "house.fill")
                                }
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(
                            top: 6,
                            leading: AppTheme.screenHorizontalMargin,
                            bottom: 6,
                            trailing: AppTheme.screenHorizontalMargin
                        ))
                        .moveDisabled(location.isCurrentLocation)
                        .deleteDisabled(location.isCurrentLocation)
                    }
                    .onDelete { indexSet in
                        for idx in indexSet {
                            guard idx < filteredLocations.count else { continue }
                            let loc = filteredLocations[idx]
                            if !loc.isCurrentLocation {
                                locationsManager.removeLocation(id: loc.id)
                            }
                        }
                    }
                    .onMove { fromOffsets, toOffset in
                        locationsManager.moveLocation(fromOffsets: fromOffsets, toOffset: toOffset, within: filteredLocations)
                    }

                    // Empty state when only Current location exists and not searching
                    if !locationsManager.locations.contains(where: { !$0.isCurrentLocation }) && searchText.isEmpty {
                        Section {
                            WeatherCard(cornerRadius: AppTheme.radiusCard, padding: AppTheme.spacingLarge) {
                                VStack(spacing: AppTheme.cardInnerGap) {
                                    Image(systemName: "building.2.crop.circle")
                                        .font(.system(size: 38))
                                        .foregroundStyle(AppTheme.textSecondary)

                                    Text("Add your first city")
                                        .font(AppFont.headline)
                                        .foregroundStyle(AppTheme.textPrimary)

                                    Text("Search and save cities to track their weather and quickly switch between them.")
                                        .font(AppFont.subheadline)
                                        .foregroundStyle(AppTheme.textSecondary)
                                        .multilineTextAlignment(.center)

                                    Button {
                                        showCitySearch = true
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "plus")
                                            Text("Add City")
                                        }
                                        .font(AppFont.subheadlineSemibold)
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 10)
                                        .background(Capsule().fill(Color(red: 0.11, green: 0.44, blue: 0.74)))
                                    }
                                    .accessibilityIdentifier("empty_add_city_button")
                                    .padding(.top, 4)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(
                                top: 10,
                                leading: AppTheme.screenHorizontalMargin,
                                bottom: 10,
                                trailing: AppTheme.screenHorizontalMargin
                            ))
                        }
                    }

                    // Hint + legal
                    Section {
                        VStack(alignment: .center, spacing: 8) {
                            Text("Tap any city to switch to its live weather.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)

                            AttributionView()
                                .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.bottom, AppTheme.tabBarClearance)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .searchable(text: $searchText, prompt: "Search saved cities")
                    .environment(\.editMode, $editMode)
                }
            }
            .navigationTitle("Locations")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Group {
                        if reduceTransparency {
                            HStack(spacing: 2) {
                                EditButton()
                                    .font(AppFont.subheadlineSemibold)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .accessibilityIdentifier("locations_edit_button")
                                    .padding(.horizontal, 8)
                                    .frame(minHeight: 32)

                                Button {
                                    showCitySearch = true
                                } label: {
                                    Image(systemName: "plus")
                                        .font(AppFont.subheadlineSemibold)
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .frame(minWidth: 30, minHeight: 32)
                                }
                                .accessibilityLabel("Add city")
                                .accessibilityIdentifier("add_city_button")
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color(white: 0.18), in: Capsule())
                        } else {
                            GlassEffectContainer(spacing: 2) {
                                HStack(spacing: 2) {
                                    EditButton()
                                        .font(AppFont.subheadlineSemibold)
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .accessibilityIdentifier("locations_edit_button")
                                        .padding(.horizontal, 8)
                                        .frame(minHeight: 32)

                                    Button {
                                        showCitySearch = true
                                    } label: {
                                        Image(systemName: "plus")
                                            .font(AppFont.subheadlineSemibold)
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .frame(minWidth: 30, minHeight: 32)
                                    }
                                    .accessibilityLabel("Add city")
                                    .accessibilityIdentifier("add_city_button")
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .task {
            updateCurrentLocationHeader()
            await fetchWeatherForLocations(locationsManager.locations)
        }
        .onChange(of: locationsManager.locations.map(\.id)) { _, _ in
            fetchTask?.cancel()
            fetchTask = Task {
                await fetchWeatherForLocations(locationsManager.locations)
            }
        }
        .sheet(isPresented: $showCitySearch) {
            CitySearchSheet(
                condition: condition,
                symbolName: symbolName,
                searchService: citySearchService
            ) { savedLocation in
                let targetLocation = locationsManager.addLocation(savedLocation)
                onSelectLocation?(targetLocation)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.hidden)
        }
    }

    private var filteredLocations: [SavedLocation] {
        if searchText.isEmpty { return locationsManager.locations }
        return locationsManager.locations.filter {
            $0.cityName.localizedCaseInsensitiveContains(searchText) ||
            $0.regionName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func isLocationSelected(_ location: SavedLocation) -> Bool {
        if location.isCurrentLocation {
            return locationsManager.selectedLocationId == nil || locationsManager.selectedLocationId == location.id
        }
        return locationsManager.selectedLocationId == location.id
    }

    private func updateCurrentLocationHeader() {
        let subtitle = (locationService.currentStatus == .live)
            ? "Current GPS location"
            : "Default location"
        locationsManager.updateCurrentLocationHeader(
            cityName: locationService.currentCityName,
            subtitle: subtitle
        )
    }

    // MARK: - Concurrent Per-City Weather Fetching (Max 3 concurrent requests, with Cache)
    private func fetchWeatherForLocations(_ locations: [SavedLocation]) async {
        // Step 1: Pre-populate any cached records immediately
        for loc in locations {
            if let cached = loadCachedSummary(for: loc) {
                weatherSummaries[loc.id] = (cached.weather.temperature, cached.weather.weatherSymbolName)
            }
        }

        // Step 2: Determine which locations need network fetch
        let needed = locations.filter { loc in
            guard let cached = loadCachedSummary(for: loc) else { return true }
            return !cached.isFresh
        }

        guard !needed.isEmpty else { return }

        // Step 3: Concurrency pool with at most 3 concurrent requests
        await withTaskGroup(of: (UUID, (Double, String)?).self) { group in
            var iterator = needed.makeIterator()
            for _ in 0..<3 {
                if let next = iterator.next() {
                    group.addTask { (next.id, await self.fetchSingleWeather(for: next)) }
                }
            }
            for await (id, res) in group {
                if let res { self.weatherSummaries[id] = res }
                if let next = iterator.next() {
                    group.addTask { (next.id, await self.fetchSingleWeather(for: next)) }
                }
            }
        }
    }

    private func loadCachedSummary(for location: SavedLocation) -> CachedWeatherRecord? {
        let coord: (lat: Double, lon: Double)? = location.latitude.flatMap { lat in
            location.longitude.map { (lat, $0) }
        } ?? (location.isCurrentLocation
            ? (locationService.currentLocation?.coordinate ?? LocationService.fallbackCoordinate.coordinate)
                .selfTuple
            : nil)
        return cacheManager.load(key: cacheManager.cacheKey(for: location.cityName, coordinate: coord), allowExpired: true)
    }

    private func fetchSingleWeather(for location: SavedLocation) async -> (Double, String)? {
        do {
            let weather: Weather
            if location.isCurrentLocation {
                weather = try await weatherRepository.fetchCurrentWeather()
            } else if let lat = location.latitude, let lon = location.longitude {
                weather = try await weatherRepository.fetchWeather(
                    for: CLLocation(latitude: lat, longitude: lon),
                    cityName: location.cityName,
                    locationSubtitle: location.regionName
                )
            } else {
                return nil
            }
            return (weather.temperature, weather.weatherSymbolName)
        } catch {
            logger.error("Failed to fetch weather summary for \(location.cityName): \(error.localizedDescription)")
            return nil
        }
    }
}

private extension CLLocationCoordinate2D {
    var selfTuple: (lat: Double, lon: Double) { (latitude, longitude) }
}

#if DEBUG
#Preview("Locations") {
    let suite = UserDefaults(suiteName: "com.vedanshi.upthereapp.preview") ?? .standard
    LocationsView(
        locationsManager: SavedLocationsManager(defaults: suite),
        weatherRepository: MockWeatherRepository(),
        cacheManager: WeatherCacheManager(defaults: suite)
    )
}
#endif
