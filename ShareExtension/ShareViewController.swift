import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Share sheet entry: "Ghostune" in TikTok's share menu (Partager → Plus…).
/// Saves the link for the app, then tries to open the app so it starts downloading right away.
final class ShareViewController: UIViewController {
    private let state = ShareState()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        let host = UIHostingController(rootView: ShareCard(state: state))
        host.view.backgroundColor = .clear
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        Task { await handle() }
    }

    private func handle() async {
        guard let link = await extractLink() else {
            state.phase = .failed
            try? await Task.sleep(for: .seconds(1.6))
            extensionContext?.completeRequest(returningItems: nil)
            return
        }
        SharedInbox.add(link)
        state.phase = .added
        try? await Task.sleep(for: .seconds(0.7))
        openApp()
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// First TikTok link found in the shared items (as a URL or inside shared text).
    private func extractLink() async -> String? {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        var texts: [String] = items.compactMap { $0.attributedContentText?.string }
        for provider in items.flatMap({ $0.attachments ?? [] }) {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
               let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
                texts.insert(url.absoluteString, at: 0)
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                      let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                texts.append(text)
            }
        }
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        for text in texts {
            let matches = detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? []
            if let url = matches.compactMap(\.url).first(where: { $0.host()?.contains("tiktok.com") == true }) {
                return url.absoluteString
            }
        }
        return nil
    }

    /// Extensions can't call `UIApplication.open` directly: find the app in the responder chain.
    /// Best effort — if it doesn't work, the link is imported the next time the app opens.
    private func openApp() {
        let sel = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let r = responder {
            if r.isKind(of: NSClassFromString("UIApplication")!), r.responds(to: sel) {
                typealias OpenFn = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
                let fn = unsafeBitCast(r.method(for: sel), to: OpenFn.self)
                fn(r, sel, SharedInbox.importURL as NSURL, NSDictionary(), nil)
                return
            }
            responder = r.next
        }
    }
}

@MainActor
@Observable
final class ShareState {
    enum Phase { case working, added, failed }
    var phase: Phase = .working
}

private struct ShareCard: View {
    let state: ShareState

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(state.phase == .failed ? "🤔" : "👻").font(.system(size: 54))
                    .symbolEffect(.bounce, value: state.phase == .added)
                switch state.phase {
                case .working:
                    ProgressView()
                    Text("Envoi à Ghostune…").font(.headline)
                case .added:
                    Text("Ajouté à Ghostune").font(.headline)
                    Text("Spooky s'occupe du téléchargement").font(.subheadline).foregroundStyle(.secondary)
                case .failed:
                    Text("Aucun lien TikTok trouvé").font(.headline)
                }
            }
            .multilineTextAlignment(.center)
            .padding(28)
            .frame(maxWidth: 280)
            .background(.regularMaterial, in: .rect(cornerRadius: 24))
            .sensoryFeedback(.success, trigger: state.phase == .added)
        }
        .preferredColorScheme(.dark)
        .animation(.spring(duration: 0.35), value: state.phase)
    }
}
