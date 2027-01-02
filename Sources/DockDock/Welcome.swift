import AVFoundation
import Speech
import SwiftUI

struct Welcome: View {
    @ObservedObject var store: Store
    let close: () -> Void
    @State private var page = 0
    @State private var grants: [Bool] = []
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
            if AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) {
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
                        Text(
                            tr(
                                "macOS yeniden açmanı isterse onaydan sonra DockDock’u yeniden başlat.",
                                "If prompted, reopen DockDock after granting access.",
                                "Si se solicita, vuelve a abrir DockDock.")
                        ).font(.caption).foregroundStyle(.secondary)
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
    }
}
