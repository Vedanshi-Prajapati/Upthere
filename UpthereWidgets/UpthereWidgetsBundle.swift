import WidgetKit
import SwiftUI

@main
struct UpthereWidgetsBundle: WidgetBundle {
    var body: some Widget {
        UpthereWeatherWidget()
        UpthereQuickWeatherControl()
        UpthereAlertsControl()
        RainStartActivityWidget()
    }
}
