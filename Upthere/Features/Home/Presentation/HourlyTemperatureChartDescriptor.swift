import Accessibility
import SwiftUI

// MARK: - Audio Graph Accessibility Descriptor

struct HourlyTemperatureChartDescriptor: AXChartDescriptorRepresentable {
    let hourly: [HourlyWeather]
    let summary: String
    var unit: TemperatureUnit = .celsius

    func makeChartDescriptor() -> AXChartDescriptor {
        guard !hourly.isEmpty else {
            return AXChartDescriptor(
                title: "Hourly Temperature Forecast", summary: summary,
                xAxis: AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: []),
                yAxis: AXNumericDataAxisDescriptor(title: "Temperature", range: 0...1, gridlinePositions: []) { _ in "" },
                additionalAxes: [], series: []
            )
        }
        let xAxis = AXCategoricalDataAxisDescriptor(title: "Time", categoryOrder: hourly.map(\.time))
        let temps = hourly.map { unit.convert($0.temperature) }
        let minTemp = temps.min() ?? 0
        let maxTemp = temps.max() ?? 40

        let yAxis = AXNumericDataAxisDescriptor(
            title: "Temperature", range: minTemp...max(minTemp + 1, maxTemp), gridlinePositions: []
        ) { value in "\(Int(round(value)))°" }

        let dataPoints = hourly.map { item in
            let converted = unit.convert(item.temperature)
            return AXDataPoint(x: item.time, y: converted, additionalValues: [], label: "\(item.time): \(Int(round(converted)))°")
        }
        let series = AXDataSeriesDescriptor(name: "Hourly Temperature", isContinuous: true, dataPoints: dataPoints)

        return AXChartDescriptor(
            title: "Hourly Temperature Forecast", summary: summary,
            xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: [series]
        )
    }
}
