import SwiftUI
import SwiftData
import PhotosUI
import AVFoundation
import VisionKit
import UniformTypeIdentifiers

/// Запись голоса во временный файл.
@MainActor
@Observable
final class VoiceRecorder {
    var isRecording = false
    private var recorder: AVAudioRecorder?
    private var url: URL?

    func start() async -> Bool {
        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else { return false }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 22050,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            let r = try AVAudioRecorder(url: file, settings: settings)
            guard r.record() else { return false }
            recorder = r
            url = file
            isRecording = true
            return true
        } catch {
            return false
        }
    }

    func stop() -> Data? {
        recorder?.stop()
        recorder = nil
        isRecording = false
        guard let url else { return nil }
        defer { try? FileManager.default.removeItem(at: url) }
        return try? Data(contentsOf: url)
    }
}

@MainActor
enum AudioPlayback {
    static var current: AVAudioPlayer?

    static func play(_ data: Data) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            let player = try AVAudioPlayer(data: data)
            current = player
            player.play()
        } catch {}
    }

    static func stop() { current?.stop(); current = nil }
}

/// Сканер документов (VisionKit): каждая страница возвращается картинкой.
struct DocumentScanner: UIViewControllerRepresentable {
    var onScan: ([UIImage]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScanner
        init(_ parent: DocumentScanner) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var pages: [UIImage] = []
            for i in 0..<scan.pageCount { pages.append(scan.imageOfPage(at: i)) }
            parent.onScan(pages)
            parent.dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.dismiss() }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { parent.dismiss() }
    }
}

/// Блок «Вложения» в карточке задачи.
struct TaskAttachmentsSection: View {
    let task: TaskItem
    @Environment(\.modelContext) private var modelContext
    @Query private var items: [TaskAttachment]
    @State private var photoItem: PhotosPickerItem?
    @State private var showPhotos = false
    @State private var showCamera = false
    @State private var showFiles = false
    @State private var showScanner = false
    @State private var recorder = VoiceRecorder()
    @State private var preview: TaskAttachment?
    @State private var micDenied = false

    init(task: TaskItem) {
        self.task = task
        let id = task.id
        _items = Query(filter: #Predicate<TaskAttachment> { $0.taskID == id }, sort: \TaskAttachment.createdAt)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                Text("ВЛОЖЕНИЯ")
                    .font(.system(.caption, weight: .semibold)).tracking(0.8)
                    .foregroundStyle(DS.inkSoft)
                Spacer()
                addMenu
            }

            if recorder.isRecording {
                Button {
                    if let data = recorder.stop() { add(kind: "audio", name: "Голос \(Date.now.formatted(date: .omitted, time: .shortened))", data: data) }
                } label: {
                    Label("Остановить запись", systemImage: "stop.circle.fill")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(DS.red)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(DS.red.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                }
                .buttonStyle(PressStyle())
            }

            if items.isEmpty && !recorder.isRecording {
                Text("Фото, голос, файлы и сканы документов.")
                    .font(.footnote).foregroundStyle(DS.inkSoft)
            }
            ForEach(items) { item in
                row(item)
            }
            if micDenied {
                Text("Нет доступа к микрофону — включи его в настройках iPhone.")
                    .font(.footnote).foregroundStyle(DS.red)
            }
        }
        .card()
        .photosPicker(isPresented: $showPhotos, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, new in
            guard let new else { return }
            Task {
                if let raw = try? await new.loadTransferable(type: Data.self),
                   let data = ImageStore.compress(raw, maxSide: 1600) {
                    add(kind: "photo", name: "Фото", data: data)
                }
                photoItem = nil
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.item]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url), data.count < 25_000_000 {
                add(kind: "file", name: url.lastPathComponent, data: data)
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                if let raw = image.jpegData(compressionQuality: 0.9), let data = ImageStore.compress(raw, maxSide: 1600) {
                    add(kind: "photo", name: "Снимок", data: data)
                }
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showScanner) {
            DocumentScanner { pages in
                for (i, page) in pages.enumerated() {
                    if let raw = page.jpegData(compressionQuality: 0.85), let data = ImageStore.compress(raw, maxSide: 2000) {
                        add(kind: "scan", name: "Скан, стр. \(i + 1)", data: data)
                    }
                }
            }
            .ignoresSafeArea()
        }
        .sheet(item: $preview) { item in
            NavigationStack {
                ScrollView {
                    if let data = item.data, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit().padding()
                    }
                }
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { preview = nil } } }
            }
        }
    }

    private var addMenu: some View {
        Menu {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { showCamera = true } label: { Label("Камера", systemImage: "camera") }
            }
            Button { showPhotos = true } label: { Label("Фото из галереи", systemImage: "photo") }
            Button {
                Task {
                    let ok = await recorder.start()
                    micDenied = !ok
                }
            } label: { Label("Записать голос", systemImage: "mic") }
            Button { showFiles = true } label: { Label("Файл", systemImage: "doc") }
            if VNDocumentCameraViewController.isSupported {
                Button { showScanner = true } label: { Label("Сканировать документ", systemImage: "doc.viewfinder") }
            }
        } label: {
            Image(systemName: "paperclip")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(DS.ink)
                .frame(width: 40, height: 40)
                .background(DS.surfaceHigh, in: Circle())
        }
        .accessibilityLabel("Добавить вложение")
    }

    private func icon(_ kind: String) -> String {
        switch kind {
        case "photo": return "photo"
        case "scan": return "doc.viewfinder"
        case "audio": return "waveform"
        default: return "doc"
        }
    }

    private func row(_ item: TaskAttachment) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: icon(item.kind))
                .frame(width: 36, height: 36)
                .background(DS.surfaceHigh, in: RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
                .foregroundStyle(DS.ink)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.subheadline).foregroundStyle(DS.ink).lineLimit(1)
                Text(ByteCountFormatter.string(fromByteCount: Int64(item.data?.count ?? 0), countStyle: .file))
                    .font(.caption).foregroundStyle(DS.inkSoft)
            }
            Spacer()
            if item.kind == "audio", let data = item.data {
                Button { AudioPlayback.play(data) } label: {
                    Image(systemName: "play.circle.fill").font(.system(size: 26)).foregroundStyle(DS.accent)
                }
                .buttonStyle(.plain)
            } else if item.kind == "file", let data = item.data {
                ShareLink(item: data, preview: SharePreview(item.name)) {
                    Image(systemName: "square.and.arrow.up").foregroundStyle(DS.inkSoft)
                }
            }
            Button(role: .destructive) {
                modelContext.delete(item)
                try? modelContext.save()
            } label: { Image(systemName: "trash").foregroundStyle(DS.inkSoft) }
            .buttonStyle(.plain)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if item.kind == "photo" || item.kind == "scan" { preview = item }
        }
    }

    private func add(kind: String, name: String, data: Data) {
        modelContext.insert(TaskAttachment(taskID: task.id, kind: kind, name: name, data: data))
        task.log("Вложение: \(name)")
        try? modelContext.save()
    }
}
