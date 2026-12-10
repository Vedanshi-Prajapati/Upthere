import SwiftUI

/// Network error state shown when weather data cannot be fetched.
struct NetworkErrorView: View {
    var onRetry: () -> Void

    init(onRetry: @escaping () -> Void) {
        self.onRetry = onRetry
    }

    var body: some View {
        ZStack {
            // Darker, desaturated gradient for error state
            LinearGradient(
                colors: [
                    Color(red: 0.22, green: 0.30, blue: 0.44),
                    Color(red: 0.12, green: 0.17, blue: 0.30)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 20) {
                // Wifi-off icon
                Image(systemName: "wifi.slash")
                    .font(.largeTitle)
                    .foregroundStyle(AppTheme.textTertiary)
                    .padding(.bottom, 4)

                Text("Weather unavailable")
                    .font(.title.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                Text("We couldn't retrieve the latest forecast.\nCheck your connection and try again.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)

                // Try again button
                Button(action: onRetry) {
                    Text("Try again")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: 240, minHeight: 54)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                )
                        )
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 32)
            }
        }
    }
}

#Preview {
    NetworkErrorView(onRetry: {})
}
