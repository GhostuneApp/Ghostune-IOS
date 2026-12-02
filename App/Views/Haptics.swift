import SwiftUI
import UIKit

/// The different feelings used across the app.
enum HapticKind {
    case none
    case light      // any regular button
    case medium     // play / pause
    case rigid      // next / previous
    case soft       // unlike, gentle actions
    case selection  // toggles, pickers, shuffle, repeat
    case success    // like, add, create
    case warning    // destructive actions
}

@MainActor
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let selection = UISelectionFeedbackGenerator()
    private static let notification = UINotificationFeedbackGenerator()

    static func play(_ kind: HapticKind) {
        switch kind {
        case .none: break
        case .light: light.impactOccurred()
        case .medium: medium.impactOccurred(intensity: 0.9)
        case .rigid: rigid.impactOccurred()
        case .soft: soft.impactOccurred()
        case .selection: selection.selectionChanged()
        case .success: notification.notificationOccurred(.success)
        case .warning: notification.notificationOccurred(.warning)
        }
    }
}

// MARK: - Every button vibrates

private struct ButtonHapticKey: EnvironmentKey {
    static let defaultValue: HapticKind = .light
}

extension EnvironmentValues {
    var buttonHaptic: HapticKind {
        get { self[ButtonHapticKey.self] }
        set { self[ButtonHapticKey.self] = newValue }
    }
}

extension View {
    /// Chooses the haptic of the buttons inside this view (default: light tap).
    func buttonHaptic(_ kind: HapticKind) -> some View { environment(\.buttonHaptic, kind) }
}

/// Wraps any button style and plays a haptic when the button fires.
/// Destructive buttons automatically use the warning haptic.
struct HapticButtonStyle<Base: PrimitiveButtonStyle>: PrimitiveButtonStyle {
    var base: Base

    func makeBody(configuration: Configuration) -> some View {
        HapticButton(configuration: configuration, base: base)
    }

    private struct HapticButton: View {
        let configuration: Configuration
        let base: Base
        @Environment(\.buttonHaptic) private var kind

        var body: some View {
            Button(role: configuration.role) {
                Haptics.play(configuration.role == .destructive ? .warning : kind)
                configuration.trigger()
            } label: {
                configuration.label
            }
            .buttonStyle(base)
        }
    }
}

extension View {
    func hapticButtonStyle<S: PrimitiveButtonStyle>(_ base: S) -> some View {
        buttonStyle(HapticButtonStyle(base: base))
    }
}
