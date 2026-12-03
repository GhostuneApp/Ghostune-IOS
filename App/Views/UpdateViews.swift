import SwiftUI

/// Opens AltStore, else SideStore (where the update is installed), else the GitHub release page.
@MainActor
private func openUpdater(_ openURL: OpenURLAction) {
    let stores = ["altstore://", "sidestore://"].compactMap(URL.init(string:))
    func tryNext(_ i: Int) {
        guard i < stores.count else { openURL(UpdateChecker.releasesURL); return }
        openURL(stores[i]) { accepted in if !accepted { tryNext(i + 1) } }
    }
    tryNext(0)
}

/// Shown once when the app opens on a new version available in the source.
struct UpdateSheet: View {
    let release: UpdateChecker.Release
    let currentVersion: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 18) {
            Image("Spooky")
                .resizable()
                .frame(width: 84, height: 84)
                .clipShape(.rect(cornerRadius: 22, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.45), radius: 18, y: 6)
                .padding(.top, 28)

            VStack(spacing: 6) {
                Text("Ghostune \(release.version) est là 👻")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text("Tu as la version \(currentVersion).")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }

            if !release.notes.isEmpty {
                ScrollView {
                    Text(release.notes)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 160)
                .background(Theme.card, in: .rect(cornerRadius: 12, style: .continuous))
            }

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                Button {
                    openUpdater(openURL)
                    dismiss()
                } label: {
                    Label("Mettre à jour", lucide: "cloud-download", size: 18)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .hapticButtonStyle(.borderedProminent)
                .controlSize(.large)

                Button("Plus tard") { dismiss() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
                    .hapticButtonStyle(.plain)
            }

            Text("La mise à jour s'installe depuis AltStore ou SideStore.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// Home banner while a newer version is waiting; tapping it opens the update sheet.
struct UpdateBanner: View {
    let version: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                LucideIcon("cloud-download", size: 20)
                    .foregroundStyle(Theme.accentInk)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mise à jour disponible")
                        .font(.subheadline.weight(.semibold))
                    Text("Ghostune \(version) t'attend dans AltStore")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                LucideIcon("chevron-right", size: 16)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Theme.card, in: .rect(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.accent.opacity(0.35), lineWidth: 1))
            .contentShape(.rect(cornerRadius: 12))
        }
        .hapticButtonStyle(.plain)
        .accessibilityHint("Ouvre les détails de la mise à jour")
    }
}
