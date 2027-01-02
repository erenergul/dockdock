import AVFoundation
import Speech
import SwiftUI

struct Welcome: View {
    @ObservedObject var store: Store
    let close: () -> Void
    init(store: Store, close: @escaping () -> Void, initialPage: Int = 0) {
        self.store = store
        self.close = close
        _page = State(initialValue: (0...2).contains(initialPage) ? initialPage : 0)
    }
    @State private var page: Int
    @State private var grants: [Bool] = []
    @State private var checkingWindows = false
    @State private var lastCheck: Date?
    private var accessPane: String {
        if #available(macOS 27, *) {
            return tr(
                "Aygıt Denetimi ve Veri Erişimi", "Device Control and Data Access",
                "Control del dispositivo y acceso a datos")
        }
        return tr("Erişilebilirlik", "Accessibility", "Accesibilidad")
    }
    private var names: [String] {
        [
            tr("Canlı önizlemeler", "Live previews", "Vistas en directo"),
            tr("Pencere yönetimi", "Window controls", "Control de ventanas"),
            tr("Mikrofon", "Microphone", "Micrófono"),
            tr("Konuşma tanıma", "Speech recognition", "Reconocimiento de voz"),
        ]
    }
    private func refresh() {
        grants = [
            CGPreflightScreenCaptureAccess(), AXIsProcessTrusted(),
            AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
            SFSpeechRecognizer.authorizationStatus() == .authorized,
        ]
    }
    private func allow(_ index: Int) {
        switch index {
        case 0:
            if CGRequestScreenCaptureAccess() {
                refresh()
                return
            }
        case 1:
            checkingWindows = true
            if AXIsProcessTrustedWithOptions(
                [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
            {
                refresh()
                return
            }
        case 2 where AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined:
            Task {
                _ = await AVCaptureDevice.requestAccess(for: .audio)
                refresh()
            }
            return
        case 3 where SFSpeechRecognizer.authorizationStatus() == .notDetermined:
            SFSpeechRecognizer.requestAuthorization { _ in Task { @MainActor in refresh() } }
            return
        default: break
        }
        let pane = ["ScreenCapture", "Accessibility", "Microphone", "SpeechRecognition"][index]
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane) {
            NSWorkspace.shared.open(url)
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(
                    width: 54, height: 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text(["DockDock", tr("İzinler", "Permissions", "Permisos"), "Doki"][page]).font(
                        .system(size: 26, weight: .bold, design: .rounded))
                    Text(
                        [
                            "⌃ ⌥ W  ·  " + tr("Çalışma alanları", "Workspaces", "Espacios"),
                            tr(
                                "Yalnızca ihtiyacın olanları aç.", "Enable only what you need.",
                                "Activa solo lo que necesites."),
                            tr(
                                "⌥ ⌥  ·  Konuşmak için iki kez Option", "⌥ ⌥  ·  Double Option to speak",
                                "⌥ ⌥  ·  Doble Opción para hablar"),
                        ][page]
                    ).foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { n in
                        Capsule().fill(page == n ? Color.cyan : Color.secondary.opacity(0.28)).frame(
                            width: page == n ? 22 : 7, height: 7)
                    }
                }
            }
            Group {
                if page == 0 {
                    VStack(alignment: .leading, spacing: 18) {
                        Picker(tr("Konum", "Position", "Posición"), selection: $store.config.edge) {
                            ForEach(Edge.allCases, id: \.self) { Text($0.title).tag($0) }
                        }.pickerStyle(.segmented)
                        Picker(
                            tr("Kartlar", "Cards", "Tarjetas"),
                            selection: Binding(
                                get: { store.config.panelStyle ?? .joined },
                                set: { store.config.panelStyle = $0 })
                        ) { ForEach(PanelStyle.allCases, id: \.self) { Text($0.title).tag($0) } }.pickerStyle(
                            .segmented)
                        Toggle(
                            tr("Tam ekranda gizle", "Hide in full screen", "Ocultar en pantalla completa"),
                            isOn: $store.config.hideFullScreen.defaultTrue)
                        Toggle("DockDock Island", isOn: $store.config.islandEnabled.defaultTrue)
                        Text(
                            tr(
                                "Menü çubuğundan DockDock ayarlarını açarak temaları ve widget’ları seçebilirsin.",
                                "Choose themes and widgets in DockDock settings in the menu bar.",
                                "Elige temas y widgets en los ajustes de DockDock.")
                        ).font(.callout).foregroundStyle(.secondary)
                    }
                } else if page == 1 {
                    VStack(spacing: 11) {
                        ForEach(grants.indices, id: \.self) { i in
                            HStack {
                                Image(systemName: grants[i] ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(grants[i] ? Color.mint : Color.secondary)
                                Text(names[i])
                                Spacer()
                                Button(
                                    grants[i]
                                        ? tr("Açık", "Allowed", "Activo")
                                        : tr("İzin ver", "Allow", "Permitir")
                                ) { allow(i) }.disabled(grants[i])
                            }
                        }
                        if grants.indices.contains(1), !grants[1] {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(accessPane).font(.caption.bold()).foregroundStyle(.cyan)
                                Text(
                                    tr(
                                        "Anahtar açıkken erişim yoksa kayıt eski bir sürüme ait olabilir. Listeden yalnızca DockDock’u kaldırıp çalışan kopyayı yeniden ekle.",
                                        "If access is missing despite an enabled switch, the entry may be stale. Remove only DockDock and add this running copy again.",
                                        "Si el permiso sigue inactivo, elimina solo DockDock de la lista y vuelve a añadir esta copia."
                                    )
                                ).font(.caption).foregroundStyle(.secondary).fixedSize(
                                    horizontal: false, vertical: true)
                                HStack {
                                    Button(tr("Finder’da göster", "Show in Finder", "Ver en Finder")) {
                                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]
                                        )
                                    }
                                    Spacer()
                                    if let lastCheck {
                                        Text(lastCheck, style: .time).font(.caption).foregroundStyle(
                                            .secondary)
                                    }
                                    Button(tr("Yeniden denetle", "Check again", "Volver a comprobar")) {
                                        refresh()
                                        lastCheck = .now
                                    }
                                }.controlSize(.small)
                            }
                        } else {
                            Text(
                                tr(
                                    "macOS isterse DockDock’u yeniden aç.", "Reopen DockDock if prompted.",
                                    "Vuelve a abrir DockDock si se solicita.")
                            ).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        Label(tr("Dinliyorum", "Listening", "Escuchando"), systemImage: "waveform")
                            .foregroundStyle(.cyan).font(.headline)
                        Text("“" + tr("25 dakika odak başlat", "Start focus 25", "Iniciar enfoque 25") + "”")
                            .font(.title2)
                        Text(
                            tr(
                                "Kırmızı nokta görününce konuş. Durakladığında Doki komutu işler. × ile iptal edebilirsin.",
                                "Speak at the red dot. Pause to submit. Press × to cancel.",
                                "Habla al ver el punto rojo. Haz una pausa para enviar o pulsa × para cancelar."
                            ))
                        Text(
                            tr(
                                "Arka planda dinleme isteğe bağlıdır. Ayarlar → Doki bölümünden yönet.",
                                "Background listening is optional. Manage it in Settings → Doki.",
                                "La escucha en segundo plano es opcional. Ajustes → Doki.")
                        ).foregroundStyle(.secondary)
                    }
                }
            }.frame(maxWidth: .infinity, minHeight: 202, alignment: .leading).padding(16).background(
                .primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
            HStack {
                if page > 0 { Button(tr("Geri", "Back", "Atrás")) { page -= 1 } }
                Spacer()
                if page < 2 { Button(tr("Atla", "Skip", "Omitir"), action: close) }
                Button(page == 2 ? tr("Başla", "Done", "Listo") : tr("Devam", "Next", "Siguiente")) {
                    if page < 2 { page += 1 } else { close() }
                }.keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }.padding(26).frame(width: 492).background(
            LinearGradient(
                colors: [Color(hex: 0x202736), Color(hex: 0x16161d)], startPoint: .topLeading,
                endPoint: .bottomTrailing)
        ).environment(\.colorScheme, .dark).preferredColorScheme(.dark).onAppear { refresh() }.onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in refresh() }
        .onChange(of: page) { _, step in if step == 1 { refresh() } else { checkingWindows = false } }
        .task(id: checkingWindows) {
            guard checkingWindows else { return }
            // Settings may stay frontmost after the system authorization sheet closes.
            for _ in 0..<45 {
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                guard page == 1, grants.indices.contains(1), !grants[1] else { break }
                if AXIsProcessTrusted() {
                    refresh()
                    break
                }
            }
            checkingWindows = false
        }
    }
}
