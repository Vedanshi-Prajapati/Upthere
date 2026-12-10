import Accessibility
import SwiftUI

// MARK: - Insights Audio Graph Descriptors

struct WindSpeedChartDescriptor: AXChartDescriptorRepresentable {
    let hourly: [HourlyWeather]
    let summary: String
    var unit: WindSpeedUnit = .kmh

    func makeChartDescriptor() -> AXChartDescriptor {
        guard !hourly.isEmpty else {
            return AXChartDescriptor(
                title: "Wind Speed Forecast",
                summary: summary,
                xAxis: AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: []),
                yAxis: AXNumericDataAxisDescriptor(title: "Wind Speed", range: 0...100, gridlinePositions: []) { _ in "" },
                additionalAxes: [],
                series: []
            )
        }
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: hourly.map(\.time))
        let speeds = hourly.map { unit.convert(kmh: $0.windSpeed) }
        let maxSpeed = max(10, speeds.max() ?? 10)
        let yAxis = AXNumericDataAxisDescriptor(
            title: "Wind Speed",
            range: 0...maxSpeed,
            gridlinePositions: [0, maxSpeed / 2, maxSpeed]
        ) { value in "\(Int(round(value))) \(unit.rawValue)" }

        let dataPoints = hourly.map { item in
            let converted = unit.convert(kmh: item.windSpeed)
            return AXDataPoint(
                x: item.time,
                y: converted,
                additionalValues: [],
                label: "\(item.time): \(Int(round(converted))) \(unit.rawValue)"
            )
        }

        let series = AXDataSeriesDescriptor(
            name: "Wind Speed",
            isContinuous: true,
            dataPoints: dataPoints
        )

        return AXChartDescriptor(
            title: "Wind Speed Forecast",
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

struct OutdoorSuitabilityChartDescriptor: AXChartDescriptorRepresentable {
    let outdoor: InsightEngine.BestOutdoorWindowResult
    let summary: String
    var unit: TemperatureUnit = .celsius

    func makeChartDescriptor() -> AXChartDescriptor {
        let start = outdoor.startDate.formatted(.dateTime.hour())
        let end = outdoor.endDate.formatted(.dateTime.hour())
        let avgTempConverted = unit.convert(outdoor.averageTemperature)
        let avgTemp = Int(round(avgTempConverted))
        let lowerBound = min(0.0, avgTempConverted - 5.0)
        let upperBound = max(unit.convert(50), avgTempConverted + 5.0)
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Window", categoryOrder: [start, end])
        let yAxis = AXNumericDataAxisDescriptor(
            title: "Temperature",
            range: lowerBound...upperBound,
            gridlinePositions: []
        ) { value in "\(Int(round(value)))°" }

        let dataPoints = [
            AXDataPoint(x: start, y: avgTempConverted, additionalValues: [], label: "\(start): \(avgTemp)°"),
            AXDataPoint(x: end, y: avgTempConverted, additionalValues: [], label: "\(end): \(avgTemp)°")
        ]
        let series = AXDataSeriesDescriptor(name: "Outdoor Suitability", isContinuous: true, dataPoints: dataPoints)

        return AXChartDescriptor(
            title: "Best Outdoor Window",
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

struct UVForecastChartDescriptor: AXChartDescriptorRepresentable {
    let hourly: [HourlyWeather]
    let summary: String

    func makeChartDescriptor() -> AXChartDescriptor {
        guard !hourly.isEmpty else {
            return AXChartDescriptor(
                title: "UV Forecast",
                summary: summary,
                xAxis: AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: []),
                yAxis: AXNumericDataAxisDescriptor(title: "UV Index", range: 0...12, gridlinePositions: []) { _ in "" },
                additionalAxes: [],
                series: []
            )
        }
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: hourly.map(\.time))
        let maxUV = max(11, Double(hourly.map(\.uvIndex).max() ?? 10))
        let yAxis = AXNumericDataAxisDescriptor(
            title: "UV Index",
            range: 0...maxUV,
            gridlinePositions: [0, 3, 6, 8, 11]
        ) { value in "\(Int(round(value)))" }

        let dataPoints = hourly.map { item in
            AXDataPoint(x: item.time, y: Double(item.uvIndex), additionalValues: [], label: "\(item.time): UV \(item.uvIndex)")
        }
        let series = AXDataSeriesDescriptor(name: "UV Index", isContinuous: false, dataPoints: dataPoints)

        return AXChartDescriptor(
            title: "UV Forecast",
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

struct CloudCoverChartDescriptor: AXChartDescriptorRepresentable {
    let hourly: [HourlyWeather]
    let summary: String

    func makeChartDescriptor() -> AXChartDescriptor {
        guard !hourly.isEmpty else {
            return AXChartDescriptor(
                title: "Cloud Cover Forecast",
                summary: summary,
                xAxis: AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: []),
                yAxis: AXNumericDataAxisDescriptor(title: "Cloud Cover", range: 0...100, gridlinePositions: []) { _ in "" },
                additionalAxes: [],
                series: []
            )
        }
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: hourly.map(\.time))
        let yAxis = AXNumericDataAxisDescriptor(
            title: "Cloud Cover",
            range: 0...100,
            gridlinePositions: [0, 50, 100]
        ) { value in "\(Int(round(value)))%" }

        let dataPoints = hourly.map { item in
            let pct = Int(round(item.cloudCover * 100))
            return AXDataPoint(x: item.time, y: Double(pct), additionalValues: [], label: "\(item.time): \(pct)% clouds")
        }
        let series = AXDataSeriesDescriptor(name: "Cloud Cover", isContinuous: false, dataPoints: dataPoints)

        return AXChartDescriptor(
            title: "Cloud Cover Forecast",
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

