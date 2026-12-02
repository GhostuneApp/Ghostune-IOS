import SwiftUI

/// First-launch flow: welcome → share the collection from TikTok (Partager → Ghostune) → first sounds.
/// Pasting a link stays available as a fallback.
/// Shown once (see `OnboardingView.doneKey`); "Revoir l'introduction" in Réglages shows it again.
struct OnboardingView: View {
    static let doneKey = "onboardingDone"

    @Environment(LibraryManager.self) private var library
    @Environment(AudioPlayer.self) private var player
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @AppStorage(OnboardingView.doneKey) private var done = false

    enum Step: Int { case welcome, share, paste, receiving, importing }
    @State private var step: Step = .welcome
    @State private var collection: TTCollection?
    /// Shown on the paste step when a shared link could not be imported.
    @State private var importError: String?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            Group {
                switch step {
                case .welcome: WelcomeStep(next: { go(.share) }, skip: finish)
                case .share: ShareStep(openTikTok: openTikTok, paste: { go(.paste) }, back: { go(.welcome) }, skip: finish)
                case .paste: PasteStep(initialError: importError, back: { go(.share) }, later: finish) { c in
                    collection = c
                    go(.importing)
                }
                case .receiving: ReceivingStep()
                case .importing:
                    if let collection { ImportStep(collection: collection, listen: { listen(collection) }, home: finish) }
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .preferredColorScheme(.dark)
        // The share extension drops the link in the shared inbox, then opens the app:
        // the onboarding imports it itself (RootView leaves the inbox alone while it is shown).
        .onAppear(perform: receiveShared)
        .onOpenURL { url in if url.host() == "import" { receiveShared() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { receiveShared() }
        }
    }

    private func receiveShared() {
        guard [.welcome, .share, .paste].contains(step) else { return }
        let links = SharedInbox.drain()
        guard let first = links.first else { return }
        importError = nil
        go(.receiving)
        Task {
            do {
                let c = try await library.addCollection(link: first)
                Haptics.play(.success)
                collection = c
                go(.importing)
                for extra in links.dropFirst() { _ = try? await library.addCollection(link: extra) }
            } catch {
                Haptics.play(.warning)
                importError = LibraryManager.parseCollection(first) != nil
                    ? "Spooky n'arrive pas à lire cette collection. Vérifie qu'elle est en Public dans TikTok (⋯ → Gérer), puis partage-la à nouveau."
                    : error.localizedDescription
                go(.paste)
            }
        }
    }

    private func go(_ s: Step) {
        withAnimation(.spring(duration: 0.4, bounce: 0.1)) { step = s }
    }

    private func finish() { done = true }

    private func openTikTok() {
        // The app if installed, otherwise the website.
        openURL(URL(string: "tiktok://")!) { accepted in
            if !accepted { openURL(URL(string: "https://www.tiktok.com/")!) }
        }
    }

    private func listen(_ c: TTCollection) {
        let ready = c.trackIDs.compactMap { library.findTrack($0)?.playable }
        if !ready.isEmpty {
            player.play(ready, shuffled: false, context: ListRoute.collection(c.sourceURL).contextKey)
        }
        finish()
    }
}

// MARK: - Shared pieces

private struct StepDots: View {
    let current: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3) { i in
                Capsule()
                    .fill(i == current ? Color.white : Theme.row)
                    .frame(width: i == current ? 20 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Étape \(current + 1) sur 3")
    }
}

private struct TopBar: View {
    var back: (() -> Void)?
    var dots: Int?
    var trailing: String
    var trailingAction: () -> Void

    var body: some View {
        HStack {
            if let back {
                Button(action: back) { Image(systemName: "chevron.left").font(.title3.weight(.semibold)).frame(width: 44, height: 44) }
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Retour")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
            Spacer()
            if let dots { StepDots(current: dots) }
            Spacer()
            Button(trailing, action: trailingAction)
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 12)
    }
}

private struct PrimaryButton: View {
    let title: String
    var icon: String?
    var haptic: HapticKind = .light
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title)
            }
            .font(.headline)
            .foregroundStyle(Theme.accentInk)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.accent, in: .capsule)
        }
        .buttonHaptic(haptic)
    }
}

private struct SpookyImage: View {
    var size: CGFloat
    var body: some View {
        Image("Spooky")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.26, style: .continuous))
            .shadow(color: Theme.accent.opacity(0.55), radius: 20, y: 8)
            .accessibilityHidden(true)
    }
}

// MARK: - 1 · Bienvenue

private struct WelcomeStep: View {
    let next: () -> Void
    let skip: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            TopBar(back: nil, dots: nil, trailing: "Passer", trailingAction: skip)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    shelf
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 28)
                    Text("Tes sons TikTok, rangés comme ta musique.")
                        .font(.title.bold())
                    Text("Ghostune récupère les sons de tes collections TikTok et les garde sur ton iPhone.")
                        .font(.body).foregroundStyle(Theme.textSecondary)
                        .padding(.top, 10)
                    VStack(alignment: .leading, spacing: 14) {
                        fact("wifi.slash", "Hors ligne, sans compte, sans serveur")
                        fact("lock.fill", "Lecture écran verrouillé et AirPlay")
                        fact("arrow.triangle.2.circlepath", "Tes collections restent à jour toutes seules")
                    }
                    .padding(.top, 22)
                }
                .padding(.horizontal, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 14) {
                StepDots(current: 0)
                PrimaryButton(title: "Commencer", action: next)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
    }

    /// Spooky watching over three record-like covers (gradient placeholders, no user content yet).
    private var shelf: some View {
        ZStack(alignment: .top) {
            cover(colors: [Color(red: 1.0, green: 0.3, blue: 0.75), Theme.accent], symbol: "heart.fill")
                .rotationEffect(.degrees(-9)).offset(x: -92, y: 66).opacity(0.8)
            cover(colors: [Color(red: 0.25, green: 0.55, blue: 1.0), Theme.accent], symbol: "clock.fill")
                .rotationEffect(.degrees(9)).offset(x: 92, y: 66).opacity(0.8)
            cover(colors: [Theme.secondary, Theme.accent], symbol: "music.note")
                .offset(y: 52)
            SpookyImage(size: 84)
        }
        .frame(height: 250, alignment: .top)
        .accessibilityHidden(true)
    }

    private func cover(colors: [Color], symbol: String) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: 140, height: 140)
            .overlay(Image(systemName: symbol).font(.system(size: 52, weight: .bold)).foregroundStyle(.white))
            .shadow(color: .black.opacity(0.5), radius: 24, y: 14)
    }

    private func fact(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title3).foregroundStyle(Theme.accent).frame(width: 28)
            Text(text).font(.body)
        }
    }
}

// MARK: - 2 · Partager vers Ghostune

private struct ShareStep: View {
    let openTikTok: () -> Void
    let paste: () -> Void
    let back: () -> Void
    let skip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var frame = 0

    var body: some View {
        VStack(spacing: 0) {
            TopBar(back: back, dots: 1, trailing: "Passer", trailingAction: skip)
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 6) {
                        Text("Envoie ta collection à Ghostune")
                            .font(.title2.bold()).multilineTextAlignment(.center)
                        Text("Depuis TikTok, sans copier de lien.")
                            .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    }
                    DemoPhone(frame: frame)
                    VStack(spacing: 4) {
                        stepRow(0, "Ouvre ta collection : **Profil → Favoris → Collections**",
                                note: "Elle doit être publique (⋯ → Gérer → Public).")
                        stepRow(1, "Touche **Partager**, puis **Plus** au bout de la rangée d'apps")
                        stepRow(2, "Touche **Ghostune**",
                                note: "Absente de la liste ? Touche Modifier et active-la, une seule fois.")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 4) {
                PrimaryButton(title: "Ouvrir TikTok", icon: "arrow.up.forward.app", action: openTikTok)
                Button("Je préfère coller un lien", action: paste)
                    .font(.body.weight(.medium)).foregroundStyle(Theme.accent).frame(minHeight: 44)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 4)
        }
        .task {
            if reduceMotion { frame = 2; return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.6))
                withAnimation(.easeOut(duration: 0.45)) { frame = (frame + 1) % 3 }
            }
        }
    }

    private func stepRow(_ i: Int, _ text: LocalizedStringKey, note: String? = nil) -> some View {
        let on = frame == i
        return HStack(alignment: .top, spacing: 12) {
            Text("\(i + 1)")
                .font(.subheadline.bold())
                .foregroundStyle(on ? Theme.accentInk : .white)
                .frame(width: 26, height: 26)
                .background(on ? Theme.accent : Theme.row, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(text).font(.subheadline).foregroundStyle(on ? .primary : Theme.textSecondary)
                if let note { Text(note).font(.footnote).foregroundStyle(.tertiary) }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(on ? Theme.card : .clear, in: .rect(cornerRadius: 12))
        .animation(.easeOut(duration: 0.35), value: frame)
    }
}

/// A neutral, schematic phone replaying the three gestures (no TikTok logo or screenshot).
private struct DemoPhone: View {
    let frame: Int

    var body: some View {
        ZStack {
            switch frame {
            case 0: collections
            case 1: appRow
            default: shareList
            }
        }
        .id(frame)
        .transition(.opacity.combined(with: .offset(y: 8)))
        .padding(.horizontal, 14)
        .padding(.top, 30)
        .frame(width: 196, height: 280, alignment: .top)
        .background(Color(red: 0.08, green: 0.067, blue: 0.094))
        .clipShape(.rect(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(Color(red: 0.14, green: 0.125, blue: 0.17), lineWidth: 5))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
        .accessibilityHidden(true)
    }

    private func header(_ title: String, _ icon: String) -> some View {
        HStack { Text(title).font(.caption.bold()); Spacer(); Image(systemName: icon).font(.caption2) }
    }

    private func tile(_ colors: [Color], ring: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .aspectRatio(1, contentMode: .fit)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(ring ? Theme.accent : .clear, lineWidth: 2).padding(-2))
    }

    private var palette: [[Color]] {
        [[Theme.secondary, Theme.accent], [Color(red: 1.0, green: 0.3, blue: 0.75), Theme.accent],
         [Color(red: 0.25, green: 0.55, blue: 1.0), Theme.secondary], [Theme.night, Theme.accent]]
    }

    private var grey: Color { Color(red: 0.18, green: 0.16, blue: 0.22) }

    private var collections: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("@toi", "ellipsis")
            HStack(spacing: 12) {
                Text("Vidéos").foregroundStyle(.tertiary)
                Text("Favoris").overlay(alignment: .bottom) { Rectangle().frame(height: 2).offset(y: 4) }
                Text("Likes").foregroundStyle(.tertiary)
            }
            .font(.system(size: 10, weight: .semibold))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
                ForEach(0..<4) { i in tile(palette[i], ring: i == 0) }
            }
            .padding(.top, 4)
        }
    }

    /// The collection's share menu: a row of apps ending with "Plus".
    private var appRow: some View {
        ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                header("Gym", "square.and.arrow.up")
                HStack(spacing: 6) { tile(palette[0]); tile(palette[1]) }
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Partager").font(.system(size: 10.5, weight: .semibold))
                HStack(spacing: 9) {
                    ForEach(0..<3) { _ in Circle().fill(grey).frame(width: 30) }
                    VStack(spacing: 3) {
                        Circle().fill(grey).frame(width: 30)
                            .overlay(Image(systemName: "ellipsis").font(.system(size: 11, weight: .bold)))
                            .overlay(Circle().stroke(Theme.accent, lineWidth: 2).padding(-2))
                        Text("Plus").font(.system(size: 8, weight: .semibold))
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.row, in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))
            .padding(.horizontal, -14)
        }
        .frame(height: 250)
    }

    /// The iOS share sheet list, with Ghostune in it.
    private var shareList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Partager avec…").font(.system(size: 10.5, weight: .semibold)).padding(.bottom, 4)
            ForEach(0..<2) { _ in listRow(icon: AnyView(RoundedRectangle(cornerRadius: 5).fill(grey)), title: nil) }
            listRow(icon: AnyView(Image("Spooky").resizable().clipShape(.rect(cornerRadius: 5, style: .continuous))), title: "Ghostune")
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.accent, lineWidth: 2))
            ForEach(0..<2) { _ in listRow(icon: AnyView(RoundedRectangle(cornerRadius: 5).fill(grey)), title: nil) }
            Text("Modifier…").font(.system(size: 9.5, weight: .medium)).foregroundStyle(Theme.textSecondary).padding(.top, 2)
        }
    }

    private func listRow(icon: AnyView, title: String?) -> some View {
        HStack(spacing: 8) {
            icon.frame(width: 22, height: 22)
            if let title {
                Text(title).font(.system(size: 10.5, weight: .semibold))
            } else {
                Capsule().fill(grey).frame(width: 64, height: 6)
            }
            Spacer(minLength: 0)
        }
        .padding(6)
        .background(Theme.card, in: .rect(cornerRadius: 9))
    }
}

// MARK: - En attente du lien partagé

private struct ReceivingStep: View {
    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            SpookyImage(size: 110)
                .phaseAnimator([0.0, 1.0]) { v, p in
                    v.offset(y: p == 0 ? -6 : 6).rotationEffect(.degrees(p == 0 ? -3 : 3))
                } animation: { _ in .easeInOut(duration: 0.9) }
            Text("Spooky lit ta collection…").font(.title2.bold())
            Text("Ça prend quelques secondes.").font(.body).foregroundStyle(Theme.textSecondary)
            ProgressView().tint(Theme.accent)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }
}

// MARK: - 3 · Coller

private struct PasteStep: View {
    var initialError: String?
    let back: () -> Void
    let later: () -> Void
    let added: (TTCollection) -> Void

    @Environment(LibraryManager.self) private var library
    @State private var link = ""
    @State private var loading = false
    @State private var error: String?
    @FocusState private var fieldFocused: Bool

    private var detected: (title: String, subtitle: String)? {
        let t = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.contains("tiktok.com") else { return nil }
        if let c = LibraryManager.parseCollection(t) { return (c.title.isEmpty ? "Collection" : c.title, "Collection de @\(c.owner)") }
        if t.contains("/video/") { return ("Vidéo TikTok", "Un seul son") }
        return ("Lien TikTok", "Spooky va l'ouvrir")
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(back: back, dots: 2, trailing: "Plus tard", trailingAction: later)
            ScrollView {
                VStack(spacing: 0) {
                    SpookyImage(size: 76)
                        .phaseAnimator(loading ? [0.0, 1.0] : [0.0]) { v, p in
                            v.offset(y: p == 0 ? -5 : 5)
                        } animation: { _ in .easeInOut(duration: 0.9) }
                        .padding(.top, 20)
                    Text(loading ? "Spooky lit ta collection…" : "Donne le lien à Spooky")
                        .font(.title.bold()).multilineTextAlignment(.center)
                        .padding(.top, 18)
                    Text(loading ? "Ça prend quelques secondes." : "Il récupère chaque son de la collection et le garde hors ligne.")
                        .font(.body).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                        .padding(.top, 10)

                    // System paste button: no clipboard-access alert.
                    PasteButton(payloadType: String.self) { strings in
                        guard let s = strings.first else { return }
                        Task { @MainActor in
                            link = s
                            error = nil
                            Haptics.play(.success)
                        }
                    }
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .tint(Theme.accent)
                    .labelStyle(.titleAndIcon)
                    .disabled(loading)
                    .padding(.top, 26)

                    field.padding(.top, 14)

                    if let d = detected, error == nil {
                        HStack(spacing: 12) {
                            Image(systemName: "rectangle.stack.fill")
                                .font(.title3).foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(Theme.gradient, in: .rect(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(d.title).font(.headline).lineLimit(1)
                                Text(d.subtitle).font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Theme.accent)
                        }
                        .padding(12)
                        .background(Theme.card, in: .rect(cornerRadius: 16))
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    if let error {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.52))
                            Text(error).font(.subheadline)
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(Theme.card, in: .rect(cornerRadius: 14))
                        .padding(.top, 12)
                        .transition(.opacity)
                    }

                    Label("Un lien vers une seule vidéo marche aussi.", systemImage: "info.circle")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 18)
                }
                .padding(.horizontal, 24)
                .animation(.spring(duration: 0.35), value: detected?.title)
                .animation(.spring(duration: 0.35), value: error)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            .onAppear { if error == nil { error = initialError } }

            Group {
                if loading {
                    ProgressView().tint(Theme.accent).frame(height: 54)
                } else {
                    PrimaryButton(title: "Ajouter la collection", haptic: .medium) { Task { await add() } }
                        .opacity(detected == nil ? 0.4 : 1)
                        .disabled(detected == nil)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "link").foregroundStyle(.secondary)
            TextField("ou colle le lien ici…", text: $link)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .focused($fieldFocused)
                .onSubmit { Task { await add() } }
                .disabled(loading)
            if !link.isEmpty && !loading {
                Button { link = ""; error = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .accessibilityLabel("Effacer")
            }
        }
        .padding(14)
        .background(Theme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(fieldFocused || detected != nil ? Theme.accent : .clear, lineWidth: 1.5))
        .onChange(of: link) { _, _ in error = nil }
    }

    private func add() async {
        let t = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !loading, !t.isEmpty else { return }
        guard t.contains("tiktok.com") else {
            error = "Ce lien ne vient pas de TikTok. Copie le lien depuis Partager → Copier le lien."
            Haptics.play(.warning)
            return
        }
        fieldFocused = false
        loading = true
        do {
            let c = try await library.addCollection(link: t)
            Haptics.play(.success)
            added(c)
        } catch {
            loading = false
            self.error = LibraryManager.parseCollection(t) != nil
                ? "Spooky n'arrive pas à lire cette collection. Vérifie qu'elle est en Public dans TikTok (⋯ → Gérer), puis réessaie."
                : error.localizedDescription
            Haptics.play(.warning)
        }
    }
}

// MARK: - 4 · Premiers sons

private struct ImportStep: View {
    let collection: TTCollection
    let listen: () -> Void
    let home: () -> Void

    @Environment(LibraryManager.self) private var library

    private var tracks: [Track] { collection.trackIDs.compactMap { library.findTrack($0) } }

    var body: some View {
        let all = tracks
        let ready = all.filter { $0.status == .done }.count
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        SpookyImage(size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ready == all.count ? "« \(collection.title) » est prête" : "Spooky range « \(collection.title) »")
                                .font(.title2.bold()).lineLimit(2)
                            Text("\(ready) son\(ready > 1 ? "s" : "") sur \(all.count)")
                                .font(.subheadline).monospacedDigit().foregroundStyle(Theme.textSecondary)
                                .contentTransition(.numericText())
                        }
                    }
                    .padding(.top, 24)
                    ProgressView(value: Double(ready), total: Double(max(all.count, 1)))
                        .tint(Theme.accent)
                        .padding(.top, 16)
                        .animation(.easeOut, value: ready)

                    VStack(spacing: 0) {
                        ForEach(all.prefix(6), id: \.videoID) { t in
                            TrackRow(track: t, isCurrent: false).frame(minHeight: 62)
                        }
                    }
                    .padding(.top, 14)

                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "square.and.arrow.up").foregroundStyle(Theme.accent)
                        Text("**Pour ajouter une autre collection :** dans TikTok, touche **Partager → Ghostune**.")
                            .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    }
                    .padding(14)
                    .background(Theme.card, in: .rect(cornerRadius: 14))
                    .padding(.top, 14)
                }
                .padding(.horizontal, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 4) {
                PrimaryButton(title: ready == 0 ? "Premiers sons en route…" : "Écouter maintenant", icon: "play.fill", haptic: .medium, action: listen)
                    .opacity(ready == 0 ? 0.4 : 1)
                    .disabled(ready == 0)
                Button("Aller à l'accueil", action: home)
                    .font(.body.weight(.medium)).foregroundStyle(Theme.accent).frame(minHeight: 44)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 4)
        }
    }
}
