import AVFoundation
import SwiftUI
import WebKit

#if canImport(Translation)
    import Translation
#endif

enum Arithmetic {
    static func calculate(_ lhs: Double, _ op: String, _ rhs: Double) -> Double? {
        let result: Double
        switch op {
        case "+": result = lhs + rhs
        case "−": result = lhs - rhs
        case "×": result = lhs * rhs
        case "÷": result = lhs / rhs
        default: return nil
        }
        return result.isFinite ? result : nil
    }
}

struct Calculator {
    private(set) var screen = "0"
    private(set) var op = ""
    private var lhs: Double?
    private var replace = false
    private var repeatOp: String?
    private var operand: Double?
    mutating func key(_ k: String) {
        if k == "AC" || screen == "—" {
            self = Calculator()
            if k == "AC" { return }
        }
        let value = Double(screen) ?? 0
        if ["+", "−", "×", "÷", "="].contains(k) {
            if k == "=", let repeated = repeatOp, let last = operand, op.isEmpty {
                apply(value, repeated, last)
                return
            }
            if let lhs, !replace || k == "=" {
                apply(lhs, op, value)
                if screen == "—" { return }
                if k == "=" {
                    repeatOp = op
                    operand = value
                }
            }
            if k != "=" {
                repeatOp = nil
                operand = nil
            }
            op = k == "=" ? "" : k
            lhs = k == "=" ? nil : Double(screen)
            replace = true
        } else if k == "±" || k == "%" {
            let number =
                k == "±" ? -value : (op == "+" || op == "−" ? (lhs ?? 0) * (value / 100) : value / 100)
            screen = number.isFinite ? String(format: "%.12g", number) : "—"
            repeatOp = nil
            replace = false
        } else if k == "⌫" {
            if !replace {
                screen = String(screen.dropLast())
                if screen.isEmpty || screen == "-" || screen.contains("e") { screen = "0" }
            }
        } else if k == "." || (k.count == 1 && k.first?.isNumber == true) {
            if replace {
                screen = "0"
                replace = false
            }
            repeatOp = nil
            guard screen.count < 15 else { return }
            if k == "." {
                if !screen.contains(".") { screen += "." }
            } else {
                screen = screen == "0" ? k : screen == "-0" ? "-" + k : screen + k
            }
        }
    }
    private mutating func apply(_ a: Double, _ sign: String, _ b: Double) {
        if let result = Arithmetic.calculate(a, sign, b) {
            screen = String(format: "%.12g", result)
        } else {
            self = Calculator()
            screen = "—"
        }
        replace = true
    }
}
struct CalculatorCard: View {
    let state: ToolState
    @State private var calculator = Calculator()
    let keys = [
        "AC", "±", "%", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ".", "⌫", "=",
    ]
    var body: some View {
        VStack {
            HStack {
                Text(calculator.op).foregroundStyle(.orange)
                Spacer()
                Text(calculator.screen).font(.system(size: 29, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.55).textSelection(.enabled)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4)) {
                ForEach(keys, id: \.self) { k in
                    Button {
                        calculator.key(k)
                        state.summaries[.calculator] = calculator.screen
                    } label: {
                        Text(k).font(.title3).frame(maxWidth: .infinity, minHeight: 33).background(
                            ["+", "−", "×", "÷", "="].contains(k)
                                ? Color.orange.opacity(0.68) : Color.primary.opacity(0.1),
                            in: RoundedRectangle(cornerRadius: 9))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

struct CaptureCard: View {
    let store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<3, id: \.self) { i in
                Button {
                    store.cards.dismiss(immediately: true)
                    store.popover = nil
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        if i == 2 { store.signals.recording = .now }
                        defer { if i == 2 { store.signals.recording = nil } }
                        let file = URL.desktopDirectory.appendingPathComponent(
                            "DockDock-" + UUID().uuidString.prefix(8) + (i == 2 ? ".mov" : ".png"))
                        do {
                            _ = try await LocalUtility.output(
                                "/usr/sbin/screencapture", ["-i", ["-s", "-w", "-v"][i], file.path])
                            if FileManager.default.fileExists(atPath: file.path) {
                                NSWorkspace.shared.activateFileViewerSelecting([file])
                            }
                            store.tools.summaries[.capture] =
                                FileManager.default.fileExists(atPath: file.path)
                                ? tr("Kaydedildi", "Saved", "Guardado") : nil
                        } catch {
                            store.tools.summaries[.capture] = tr(
                                "Kayıt yapılmadı", "Not saved", "Sin guardar")
                        }
                    }
                } label: {
                    Label(
                        [
                            tr("Alan seç", "Select region", "Área"), tr("Pencere", "Window", "Ventana"),
                            tr("Ekran kaydı", "Record screen", "Grabar pantalla"),
                        ][i], systemImage: ["crop", "macwindow", "record.circle"][i]
                    )
                    .frame(maxWidth: .infinity, alignment: .leading).padding(7).background(
                        .primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                }.buttonStyle(.plain)
            }
            Text(
                tr(
                    "Masaüstüne kaydedilir · Esc ile iptal", "Saves to Desktop · Esc to cancel",
                    "Escritorio · Esc para cancelar")
            ).font(.caption)
        }
    }
}

struct MirrorCard: View {
    @State private var enabled = false
    @State private var denied = false
    @State private var permission: Task<Void, Never>?
    var body: some View {
        VStack(spacing: 10) {
            if enabled { CameraPreview().frame(height: 200).clipShape(RoundedRectangle(cornerRadius: 15)) }
            Button(
                enabled ? tr("Kapat", "Stop", "Detener") : tr("Kamerayı aç", "Start camera", "Activar cámara")
            ) {
                if enabled {
                    enabled = false
                    return
                }
                permission = Task {
                    let ok = await AVCaptureDevice.requestAccess(for: .video)
                    guard !Task.isCancelled else { return }
                    permission = nil
                    enabled = ok && AVCaptureDevice.default(for: .video) != nil
                    denied = !enabled
                }
            }.disabled(permission != nil)
            if permission != nil { ProgressView().controlSize(.small) }
            if denied {
                Text(
                    tr(
                        "Kamera bulunamadı veya izin yok.", "Camera unavailable or permission denied.",
                        "Cámara no disponible o sin permiso."))
            }
            Text(
                tr(
                    "Yalnızca önizleme · Kayıt yok", "Preview only · No recording",
                    "Solo vista previa · Sin grabación")
            ).font(.caption)
        }.onDisappear {
            permission?.cancel()
            permission = nil
            enabled = false
        }
    }
}

private struct CameraPreview: NSViewRepresentable {
    final class Coordinator {
        let session = AVCaptureSession()
        let queue = DispatchQueue(label: "dockdock.camera")
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let controller = context.coordinator
        let layer = AVCaptureVideoPreviewLayer(session: controller.session)
        layer.videoGravity = .resizeAspectFill
        view.wantsLayer = true
        view.layer = layer
        controller.queue.async {
            guard let device = AVCaptureDevice.default(for: .video),
                let input = try? AVCaptureDeviceInput(device: device), controller.session.canAddInput(input)
            else { return }
            controller.session.addInput(input)
            controller.session.startRunning()
            DispatchQueue.main.async {
                if let c = layer.connection, c.isVideoMirroringSupported {
                    c.automaticallyAdjustsVideoMirroring = false
                    c.isVideoMirrored = true
                }
            }
        }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        coordinator.queue.async { coordinator.session.stopRunning() }
    }
}

struct TranslationCard: View {
    let state: ToolState
    @State private var input = ""
    @State private var output = ""
    @State private var sourceText = ""
    @State private var language = "tr"
    @State private var request: UUID?
    @State private var presenting = false
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            TextEditor(text: $input).font(.body).frame(height: 65).clipShape(
                RoundedRectangle(cornerRadius: 7))
            #if canImport(Translation)
                if #available(macOS 15.0, *) {
                    HStack {
                        Picker("", selection: $language) {
                            ForEach(["tr", "en", "es", "de", "fr", "it", "ja"], id: \.self) { lang in
                                Text(Locale.current.localizedString(forLanguageCode: lang) ?? lang).tag(lang)
                            }
                        }.labelsHidden()
                        Button(tr("Çevir", "Translate", "Traducir")) {
                            sourceText = input
                            output = ""
                            request = UUID()
                        }.disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    if let request {
                        TranslationResult(input: input, language: language, output: $output).id(request)
                    }
                } else if #available(macOS 14.4, *) {
                    Button(tr("Çevir", "Translate", "Traducir")) { presenting = true }
                        .disabled(input.isEmpty)
                        .translationPresentation(isPresented: $presenting, text: input) { output = $0 }
                } else {
                    Text("Apple Translation · macOS 14.4+")
                }
            #else
                Text("Apple Translation · macOS 14.4+")
            #endif
            if !output.isEmpty {
                ScrollView {
                    Text(output).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: 85)
            }
        }.onChange(of: language) {
            request = nil
            output = ""
        }
        .onChange(of: input) { _, value in
            if value != sourceText {
                request = nil
                output = ""
            }
        }.onAppear {
            if let value = state.translation {
                sourceText = value
                state.translation = nil
                input = value
                request = UUID()
                presenting = true
            }
        }
    }
}
#if canImport(Translation)
    @available(macOS 15.0, *)
    private struct TranslationResult: View {
        let input: String
        let language: String
        @Binding var output: String
        var body: some View {
            Color.clear.frame(height: 1).translationTask(
                source: nil, target: Locale.Language(identifier: language)
            ) { session in
                do {
                    let result = try await session.translate(input)
                    try Task.checkCancellation()
                    output = result.targetText
                } catch { if !Task.isCancelled { output = error.localizedDescription } }
            }
        }
    }
#endif

struct HTMLCard: View {
    @AppStorage("localCardHTML") private var saved = ""
    @State private var source = ""
    @State private var running = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if running {
                LocalPage(html: source).frame(height: 190).clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                TextEditor(text: $source).font(.system(.caption, design: .monospaced)).frame(height: 155)
            }
            Text(
                tr(
                    "Yerel HTML · Yalnızca kendi kodunu çalıştır.", "Local HTML · Run only your own code.",
                    "HTML local · Ejecuta solo tu código.")
            ).font(.caption)
            Button(
                running
                    ? tr("Düzenle", "Edit", "Editar")
                    : tr("Kaydet ve çalıştır", "Save and run", "Guardar y ejecutar")
            ) {
                if !running { saved = source }
                running.toggle()
            }.disabled(source.utf8.count > 65536)
        }.onAppear {
            source =
                saved.isEmpty
                ? "<h2 id='time'></h2><script>setInterval(()=>document.getElementById('time').textContent=new Date().toLocaleTimeString(),1000)</script>"
                : saved
        }
    }
}

private struct LocalPage: NSViewRepresentable {
    let html: String
    final class Gate: NSObject, WKNavigationDelegate {
        func webView(
            _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            decisionHandler(action.request.url?.scheme == "about" ? .allow : .cancel)
        }
    }
    func makeCoordinator() -> Gate { Gate() }
    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        let escaped = html.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(
            of: "\"", with: "&quot;"
        ).replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        web.loadHTMLString(
            """
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; frame-src 'self' about:; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; form-action 'none'; base-uri 'none'">
            <style>body{margin:0;background:#171a2b}iframe{border:0;width:100%;height:100%}</style>
            <iframe sandbox="allow-scripts" srcdoc="<style>body{font:16px system-ui;color:white}</style>\(escaped)"></iframe>
            """, baseURL: nil)
        return web
    }
    static func dismantleNSView(_ view: WKWebView, coordinator: Gate) {
        view.stopLoading()
        view.navigationDelegate = nil
        view.loadHTMLString("", baseURL: nil)
    }
    func updateNSView(_ view: WKWebView, context: Context) {}
}
