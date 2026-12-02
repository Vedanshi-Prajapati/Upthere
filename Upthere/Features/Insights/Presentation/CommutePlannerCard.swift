import SwiftUI

struct CommutePlannerCard: View {
    @Bindable var viewModel: CommutePlannerViewModel
    let originWeather: Weather?
    let savedCities: [SavedLocation]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.weatherFormatter) private var weatherFormatter
    @State private var showDestinationSearch = false

    var body: some View {
        WeatherCard(
            cornerRadius: AppTheme.radiusCard,
            padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
        ) {
            VStack(alignment: .leading, spacing: 12) {
                headerRow
                destinationControlRow
                savedCityQuickChips
                departureRow
                planContent
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
        .accessibilityIdentifier("commute_planner_card")
        .sheet(isPresented: $showDestinationSearch) {
            CitySearchSheet(
                condition: originWeather?.condition,
                symbolName: originWeather?.weatherSymbolName
            ) { selected in
                Task {
                    await viewModel.selectDestination(selected, originWeather: originWeather)
                }
            }
        }
    }

    private var headerRow: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "car.fill")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textTertiary)
                Text("Commute planner")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer()

            if viewModel.selectedDestination != nil {
                Button("Clear") {
                    viewModel.clearDestination()
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textTertiary)
                .accessibilityIdentifier("commute_clear_button")
            }
        }
    }

    private var destinationControlRow: some View {
        Button {
            showDestinationSearch = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.accent)

                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.selectedDestination?.cityName ?? "Choose destination")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    if let region = viewModel.selectedDestination?.regionName, !region.isEmpty {
                        Text(region)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("commute_destination_button")
    }

    @ViewBuilder
    private var savedCityQuickChips: some View {
        let nonCurrentCities = savedCities.filter { !$0.isCurrentLocation && $0.latitude != nil && $0.longitude != nil }
        if viewModel.selectedDestination == nil, !nonCurrentCities.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(nonCurrentCities.prefix(4)) { city in
                        Button {
                            Task {
                                await viewModel.selectDestination(city, originWeather: originWeather)
                            }
                        } label: {
                            Text(city.cityName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(0.10))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var departureRow: some View {
        if viewModel.selectedDestination != nil {
            HStack {
                Text("Departure")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                DatePicker(
                    "Departure",
                    selection: Binding(
                        get: { viewModel.departureDate },
                        set: { newValue in
                            Task {
                                await viewModel.updateDeparture(newValue, originWeather: originWeather)
                            }
                        }
                    ),
                    displayedComponents: [.hourAndMinute]
                )
                .labelsHidden()
                .colorScheme(.dark)
            }
        }
    }

    @ViewBuilder
    private var planContent: some View {
        if viewModel.isLoading {
            HStack(spacing: 8) {
                ProgressView().tint(.white)
                Text("Checking route weather...")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.top, 4)
        } else if let error = viewModel.errorMessage {
            Text(error)
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 2)
        } else if let result = viewModel.planResult {
            resultView(result)
        } else {
            Text("Pick a destination to preview weather along your drive.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func resultView(_ result: CommutePlanResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(result.summary.verdict.localizedHeadline)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)

            let durationMinutes = max(1, Int(round(result.travelTime / 60)))
            let distanceText = weatherFormatter.visibility(result.distance / 1000.0)
            let peakRain = Int((result.summary.peakPrecipitationChance * 100).rounded())
            Text("\(durationMinutes) min · \(distanceText) · \(peakRain)% max rain")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            checkpointsGrid(legs: result.summary.legs)
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func checkpointsGrid(legs: [CommuteLegWeather]) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible()), GridItem(.flexible())]
            : Array(repeating: GridItem(.flexible(), spacing: 8), count: max(1, legs.count))

        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(legs) { leg in
                VStack(spacing: 4) {
                    Text(leg.eta.formatted(.dateTime.hour().minute()))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AppTheme.textTertiary)
                    Image(systemName: leg.symbolName)
                        .font(.subheadline)
                        .symbolRenderingMode(.multicolor)
                    Text(weatherFormatter.temp(leg.temperature))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    let rainPct = Int((leg.precipitationChance * 100).rounded())
                    Text("\(rainPct)%")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                )
            }
        }
    }
}
