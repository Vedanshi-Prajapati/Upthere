import SwiftUI

/// Splash screen shown on app launch.
/// Displays the UpThere logo, app name, and tagline.
struct SplashView: View {
    init() {}

    var body: some View {
        ZStack {
            SkyBackgroundView(scene: .clearDay)

            VStack(spacing: AppTheme.spacingMedium) {
                // App icon
                Image("AppLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(Color.white.opacity(0.24), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.28), radius: 16, x: 0, y: 8)
                    .padding(.bottom, 6)

                Text("UpThere")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                Text("Weather, understood.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 2)
        }
    }
}

#Preview {
    SplashView()
}
