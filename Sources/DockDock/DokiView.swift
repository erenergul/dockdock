import SwiftUI

struct DokiView: View {
    @ObservedObject var doki: Doki
    let layout: IslandGeometry
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var tint: Color {
        switch doki.phase {
        case .success: .mint
        case .failure, .review: .orange
        default: .cyan
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform").foregroundStyle(tint)
                    Text("Doki").fontWeight(.bold)
                }.frame(maxWidth: .infinity)
                Color.clear.frame(width: layout.cutout)
                HStack(spacing: 6) {
                    if doki.phase == .listening { Circle().fill(.red).frame(width: 7, height: 7) }
                    Text(doki.phase.title).foregroundStyle(tint)
                    Button {
                        doki.cancel()
                    } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(
                            .white.opacity(0.75)
                        ).frame(width: 26, height: 26)
                    }.accessibilityLabel(tr("İptal", "Cancel", "Cancelar"))
                }.frame(maxWidth: .infinity)
            }.font(.system(size: 12, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(
                0.75
            )
            .padding(.horizontal, 14).frame(height: layout.band)
            switch doki.phase {
            case .starting, .listening, .transcribing, .working:
                VStack(spacing: 7) {
                    HStack(spacing: 8) {
                        if doki.phase == .listening {
                            Button {
                                doki.finishListening()
                            } label: {
                                Image(systemName: "stop.fill").font(.system(size: 11, weight: .bold))
                                    .frame(width: 28, height: 28).background(.red, in: Circle())
                            }.accessibilityLabel(tr("Bitir", "Finish", "Terminar"))
                            LinearGradient(
                                colors: [.cyan, .mint, Color(hex: 0x37a6ff), Color(hex: 0xbe90ff), .pink],
                                startPoint: .leading, endPoint: .trailing
                            )
                            .frame(width: 249, height: 29)
                            .mask {
                                HStack(spacing: 3) {
                                    ForEach(doki.levels.indices, id: \.self) { i in
                                        Capsule().frame(
                                            width: 4, height: reduced ? 9 : 3 + min(1, doki.levels[i]) * 24)
                                    }
                                }.animation(reduced ? nil : .linear(duration: 0.06), value: doki.levels)
                            }.accessibilityHidden(true)
                        } else {
                            ActivityMotion(.sweep(0), color: tint).frame(width: 240, height: 4)
                                .background(tint.opacity(0.24), in: Capsule()).frame(height: 29)
                        }
                    }
                    Text(
                        doki.transcript.isEmpty
                            ? (doki.phase == .starting
                                ? tr(
                                    "Mikrofon hazırlanıyor…", "Preparing microphone…", "Preparando micrófono…"
                                ) : tr("Bir komut söyle…", "Say a command…", "Di un comando…"))
                            : doki.transcript
                    )
                    .lineLimit(2).truncationMode(.head).multilineTextAlignment(.center).font(
                        .system(size: 15, weight: .medium))
                }.padding(.horizontal, 30)
            case .review:
                VStack(spacing: 8) {
                    Text(doki.transcript).font(.callout).foregroundStyle(.white.opacity(0.77)).lineLimit(1)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(doki.steps.indices, id: \.self) { index in
                                Label(doki.steps[index], systemImage: "\(index+1).circle.fill")
                                    .font(.system(size: 13, weight: .medium)).frame(
                                        maxWidth: .infinity, alignment: .leading
                                    ).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }.frame(height: 76)
                    HStack {
                        if doki.voiceApproval {
                            Button {
                                doki.listenForDecision()
                            } label: {
                                Label(tr("Sesle", "Voice", "Voz"), systemImage: "mic.fill")
                            }.foregroundStyle(.cyan)
                        }
                        Button(tr("Vazgeç", "Dismiss", "Cancelar")) { doki.cancel() }.padding(.horizontal, 16)
                        Button(tr("Onayla ve çalıştır", "Approve and run", "Aprobar y ejecutar")) {
                            doki.confirm()
                        }
                        .padding(.horizontal, 15).padding(.vertical, 7).background(.blue, in: Capsule())
                    }.font(.system(size: 13, weight: .semibold))
                }.padding(.horizontal, 36)
            case .success, .failure:
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(
                            systemName: doki.phase == .success
                                ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
                        ).foregroundStyle(tint)
                        Text(doki.transcript.isEmpty ? "Doki" : doki.transcript).lineLimit(1).font(.callout)
                            .foregroundStyle(.white.opacity(0.77))
                        Spacer()
                        if doki.phase == .failure, let url = Doki.permissionPage {
                            Button(tr("İzinleri aç", "Open permissions", "Abrir permisos")) {
                                NSWorkspace.shared.open(url)
                            }
                            .foregroundStyle(.cyan).font(.callout)
                        }
                        if doki.phase == .success {
                            Button {
                                doki.replay()
                            } label: {
                                Image(systemName: "speaker.wave.2.fill").frame(width: 26, height: 24)
                            }.accessibilityLabel(tr("Seslendir", "Read aloud", "Leer"))
                        }
                        Button {
                            doki.activate()
                        } label: {
                            Image(systemName: "mic.fill").frame(width: 26, height: 24)
                        }.accessibilityLabel(tr("Tekrar dinle", "Listen again", "Escuchar de nuevo"))
                    }
                    ScrollView {
                        Text(doki.result).font(.system(size: 15, weight: .medium)).frame(
                            maxWidth: .infinity, alignment: .leading
                        ).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    }.frame(height: 98)
                }.padding(.horizontal, 32)
            case .off, .standby: EmptyView()
            }
        }.frame(maxHeight: .infinity, alignment: .top)
    }
}

struct DokiSettings: View {
    @ObservedObject var doki: Doki
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Doki", systemImage: "waveform").font(.headline)
                Spacer()
                Button(tr("Şimdi dinle", "Listen now", "Escuchar ahora")) { doki.activate() }
            }
            Toggle(
                tr(
                    "Option (⌥) tuşuna iki kez basarak dinle", "Listen on double Option (⌥)",
                    "Escuchar con doble Opción (⌥)"), isOn: $doki.doubleOption)
            Toggle(
                tr("Sonuçları seslendir", "Read results aloud", "Leer resultados en voz alta"),
                isOn: $doki.readResults)
            Toggle(
                tr("“Hey Doki” ile uyandır", "Wake with “Hey Doki”", "Activar con «Hey Doki»"),
                isOn: Binding(get: { doki.wakeEnabled }, set: { doki.setWake($0) }))
            Text(
                tr(
                    "“Hey Doki” açıkken mikrofon arka planda açık kalır. Konuşma bu Mac’te tanınır. Ses kaydedilmez. Menü çubuğundan kapatabilirsin.",
                    "“Hey Doki” keeps the microphone active in the background. Recognition is on this Mac. Audio is not saved. Turn it off from the menu bar.",
                    "«Hey Doki» mantiene activo el micrófono en segundo plano. Reconocimiento local sin guardar audio. Desactívalo en la barra de menús."
                )
            )
            .foregroundStyle(.secondary).font(.caption).fixedSize(horizontal: false, vertical: true)
            DokiOptions(doki: doki)
            if doki.wakeEnabled {
                Label(
                    doki.waiting
                        ? tr(
                            "Mikrofon açık · Hey Doki bekleniyor", "Mic active · Waiting for Hey Doki",
                            "Micrófono activo · Esperando Hey Doki") : doki.phase.title,
                    systemImage: doki.waiting ? "mic.fill" : "waveform"
                ).foregroundStyle(.orange).font(.callout)
            }
        }.padding(14).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}
