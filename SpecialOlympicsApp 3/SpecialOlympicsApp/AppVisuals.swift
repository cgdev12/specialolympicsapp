import SwiftUI
import UIKit

enum AppPalette {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.52, blue: 0.55, alpha: 1)
            : UIColor(red: 0.65, green: 0.07, blue: 0.19, alpha: 1)
    })
    static let action = Color(red: 0.65, green: 0.07, blue: 0.19)
    static let ink = Color(red: 0.13, green: 0.07, blue: 0.16)
    static let hero = Color(red: 0.37, green: 0.08, blue: 0.19)
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let border = Color(uiColor: .separator).opacity(0.32)
}

struct AppCard<Content: View>: View {
    let featured: Bool
    let content: Content

    init(featured: Bool = false, @ViewBuilder content: () -> Content) {
        self.featured = featured
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(featured ? 20 : 16)
            .foregroundStyle(featured ? Color.white : Color.primary)
            .background {
                if featured {
                    RoundedRectangle(cornerRadius: 23)
                        .fill(LinearGradient(colors: [AppPalette.ink, AppPalette.hero],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    RoundedRectangle(cornerRadius: 20).fill(AppPalette.surface)
                    RoundedRectangle(cornerRadius: 20).strokeBorder(AppPalette.border, lineWidth: 1)
                }
            }
    }
}

struct AppSectionHeading: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AppEmptyState: View {
    let title: String
    let detail: String
    let icon: String

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppPalette.accent)
                    .accessibilityHidden(true)
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct AppPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .background(isEnabled ? AppPalette.action : AppPalette.canvas, in: RoundedRectangle(cornerRadius: 14))
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .opacity(configuration.isPressed ? 0.84 : 1)
    }
}

struct AppStatusLabel: View {
    let title: String
    let icon: String
    var onDark = false

    var body: some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(onDark ? Color.white : AppPalette.accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(onDark ? Color.white.opacity(0.15) : AppPalette.accent.opacity(0.10), in: Capsule())
    }
}
