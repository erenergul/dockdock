import SwiftUI

/// Report the foreground application, not its helper processes or the state of a chat.
struct DeveloperApp: Identifiable, Equatable {
    enum State { case active, background, hidden }
    let id: String
    let title: String
    let url: URL
    let state: State

    private static let known = [
        "com.openai.codex": "Codex", "com.anthropic.claudefordesktop": "Claude",
        "com.microsoft.vscode": "VS Code", "com.apple.dt.xcode": "Xcode",
        "com.todesktop.230313mzl4w4u92": "Cursor", "dev.zed.zed": "Zed",
        "com.exafunction.windsurf": "Windsurf", "com.google.antigravity": "Antigravity",
        "com.jetbrains.intellij": "IntelliJ IDEA", "com.jetbrains.pycharm": "PyCharm",
        "com.jetbrains.webstorm": "WebStorm", "com.jetbrains.phpstorm": "PhpStorm",
        "com.google.android.studio": "Android Studio", "com.openai.chat": "ChatGPT",
    ]

    init?(bundleID: String?, url: URL?, active: Bool, hidden: Bool) {
        guard let url, url.pathExtension.lowercased() == "app" else { return nil }
        let name = url.deletingPathExtension().lastPathComponent
        let key = bundleID?.lowercased() ?? name.lowercased()
        guard
            let label = Self.known[key]
                ?? [
                    "codex": "Codex", "claude": "Claude", "claude desktop": "Claude",
                    "cursor": "Cursor", "visual studio code": "VS Code", "windsurf": "Windsurf",
                ][name.lowercased()]
        else { return nil }
        id = key
        title = label
        self.url = url
        state = active ? .active : hidden ? .hidden : .background
    }

    var label: String {
        switch state {
        case .active: tr("Önde", "Frontmost", "Al frente")
        case .background: tr("Arka planda", "Background", "En segundo plano")
        case .hidden: tr("Gizli", "Hidden", "Oculta")
        }
    }

    @MainActor static func running() -> [Self] {
        var unique = Set<String>()
        return NSWorkspace.shared.runningApplications.compactMap { app -> Self? in
            guard !app.isTerminated, app.activationPolicy != .prohibited,
                let tool = Self(
                    bundleID: app.bundleIdentifier, url: app.bundleURL,
                    active: app.isActive, hidden: app.isHidden),
                unique.insert(tool.id).inserted
            else { return nil }
            return tool
        }.sorted {
            if ($0.state == .active) != ($1.state == .active) { return $0.state == .active }
            return $0.title < $1.title
        }
    }
}

struct DeveloperAppsPanel: View {
    @ObservedObject var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if store.developers.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right").font(.title)
                        .foregroundStyle(
                            .mint)
                    Text(
                        tr(
                            "Açık geliştirme aracı yok", "No developer apps running",
                            "Sin apps de desarrollo abiertas")
                    ).font(.headline)
                    Text(
                        tr(
                            "Codex, Claude veya Xcode açtığında burada görünür.",
                            "Open Codex, Claude or Xcode to see it here.",
                            "Abre Codex, Claude o Xcode para verlo aquí.")
                    )
                    .multilineTextAlignment(.center).font(.callout).opacity(0.7)
                }.frame(maxWidth: .infinity).padding(.vertical, 22)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(store.developers) { app in
                            Button {
                                store.clickIcon(.file(app.url))
                            } label: {
                                HStack(spacing: 10) {
                                    Image(nsImage: store.image(.file(app.url))).resizable().frame(
                                        width: 32, height: 32)
                                    Text(app.title).fontWeight(.semibold).lineLimit(1)
                                    Spacer()
                                    Circle().fill(app.state == .active ? .mint : .orange).frame(
                                        width: 6, height: 6)
                                    Text(app.label).font(.callout).opacity(0.8)
                                }.padding(8).background(
                                    .primary.opacity(0.075), in: RoundedRectangle(cornerRadius: 11))
                            }.buttonStyle(.plain)
                        }
                    }
                }.frame(height: min(264, CGFloat(store.developers.count) * 54 - 6))
            }
            Text(
                tr(
                    "Uygulama durumunu gösterir. Oturum ve görev içeriğini okumaz.",
                    "Shows app status only. Sessions and tasks stay private.",
                    "Solo se muestra el estado de la app. Las sesiones y tareas son privadas.")
            )
            .font(.caption).opacity(0.65).fixedSize(horizontal: false, vertical: true)
        }
    }
}
