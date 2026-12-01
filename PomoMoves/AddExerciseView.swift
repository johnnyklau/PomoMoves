import SwiftUI
import PomoCore
import SwiftData
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers
import AVFoundation

/// Add (or edit) an exercise: title, description, optional photo/video.
struct AddExerciseView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var editing: Exercise? = nil

    private enum MediaKind { case photo, video }

    @State private var title = ""
    @State private var details = ""
    @State private var mediaKind: MediaKind = .photo   // only filters the picker/camera
    @State private var media = MediaSelection()
    @State private var pickerItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var cameraUnavailable = false
    @State private var cameraPermissionDenied = false
    @State private var isSaving = false
    @State private var previewImage: UIImage?
    @State private var videoSaveFailed = false

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    field(label: "TITLE") {
                        TextField("", text: $title, prompt:
                            Text("e.g. Wall Sit").foregroundStyle(Theme.text(0.5)))
                            .textFieldInput()
                    }

                    field(label: "DESCRIPTION") {
                        TextEditor(text: $details)
                            .frame(minHeight: 88)
                            .scrollContentBackground(.hidden)
                            .textFieldInput()
                            .overlay(alignment: .topLeading) {
                                if details.isEmpty {
                                    Text("How to do it — form cues, how long to hold…")
                                        .foregroundStyle(Theme.text(0.5))
                                        .font(.system(size: 16))
                                        .padding(.horizontal, 20)
                                        .padding(.top, 23)
                                        .allowsHitTesting(false)
                                }
                            }
                    }

                    field(label: "MEDIA · OPTIONAL") {
                        Picker("Media kind", selection: $mediaKind) {
                            Text("Photo").tag(MediaKind.photo)
                            Text("Video").tag(MediaKind.video)
                        }
                        .pickerStyle(.segmented)
                        .padding(.bottom, 4)

                        HStack(spacing: 12) {
                            mediaTile(icon: "camera", text: "Take")
                            PhotosPicker(
                                selection: $pickerItem,
                                matching: mediaKind == .photo ? .images : .videos
                            ) {
                                mediaTileLabel(icon: "arrow.up", text: "Upload")
                            }
                        }
                        // Keyed on `hasMedia`, not on the decoded image: a video
                        // whose poster frame can't be generated must still be
                        // visible (and removable) — it will be saved.
                        if media.hasMedia {
                            // Base shape is sized first, then the image is
                            // drawn into it via `.overlay` — an image's
                            // `.scaledToFill()` reports an oversized "ideal"
                            // width for extreme aspect ratios, and applying
                            // `.frame`/`.clipShape` directly to the image
                            // lets that inflated size escape the intended
                            // box. Overlaying onto an already-sized shape
                            // keeps the image confined regardless of its
                            // source aspect ratio (same pattern as `ExerciseMedia`).
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Theme.surfaceDeep)
                                .frame(height: 160)
                                .frame(maxWidth: .infinity)
                                .overlay {
                                    if let previewImage {
                                        Image(uiImage: previewImage)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        Image(systemName: media.isVideo ? "video" : "photo")
                                            .font(.system(size: 30))
                                            .foregroundStyle(Theme.text(0.5))
                                    }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay {
                                    if media.isVideo, previewImage != nil {
                                        Image(systemName: "play.circle.fill")
                                            .font(.system(size: 40))
                                            .foregroundStyle(.white.opacity(0.85))
                                            .shadow(radius: 4)
                                    }
                                }
                                .overlay(alignment: .topTrailing) {
                                    Button { removeMedia() } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 22))
                                            .foregroundStyle(.white, .black.opacity(0.5))
                                    }
                                    .padding(8)
                                    .accessibilityLabel("Remove media")
                                }
                        }
                    }

                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 26)
                .padding(.top, 12)
            }
            .purpleScreen()
            .navigationTitle(editing == nil ? "New exercise" : "Edit exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.text(0.7))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(canSave ? Theme.gold : Theme.text(0.35))
                        .disabled(!canSave || isSaving)
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    // A slow load must not overwrite a newer pick (e.g. a big
                    // video still importing after the user chose a photo).
                    switch mediaKind {
                    case .photo:
                        if let data = try? await newItem.loadTransferable(type: Data.self),
                           pickerItem == newItem {
                            media.pickPhoto(data)
                        }
                    case .video:
                        if let movie = try? await newItem.loadTransferable(type: MovieFile.self),
                           pickerItem == newItem {
                            handlePickedVideo(at: movie.url)
                        }
                    }
                }
            }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraCapture(mode: mediaKind == .photo ? .photo : .video) { result in
                    showingCamera = false
                    pickerItem = nil   // supersedes any library load still in flight
                    switch result {
                    case .image(let image):
                        if let data = image.jpegData(compressionQuality: 0.85) {
                            media.pickPhoto(data)
                        }
                    case .videoURL(let url):
                        handlePickedVideo(at: url)
                    }
                } onCancel: {
                    showingCamera = false
                }
                .ignoresSafeArea()
            }
            .alert("Couldn't save video", isPresented: $videoSaveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("There was a problem saving this video. Please try again.")
            }
            .alert("Camera unavailable", isPresented: $cameraUnavailable) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This device doesn't have a camera available.")
            }
            .alert("Camera access needed", isPresented: $cameraPermissionDenied) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enable camera access in Settings to take a photo or video for this exercise.")
            }
            .onAppear(perform: loadForEditing)
            .task(id: media.imageData) {
                // Decode off the main actor and cache — otherwise a large
                // photo gets re-decoded on every keystroke while typing the
                // title/description, since this view's body re-evaluates
                // on every @State change.
                guard let imageData = media.imageData else {
                    previewImage = nil
                    return
                }
                previewImage = await Task.detached(priority: .userInitiated) { UIImage(data: imageData) }.value
            }
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func field<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(label)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Theme.gold)
            content()
        }
    }

    private func mediaTile(icon: String, text: String) -> some View {
        Button {
            requestCameraAccessIfNeeded()
        } label: { mediaTileLabel(icon: icon, text: text) }
            .buttonStyle(.plain)
    }

    private func requestCameraAccessIfNeeded() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            cameraUnavailable = true
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showingCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted {
                        showingCamera = true
                    } else {
                        cameraPermissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            cameraPermissionDenied = true
        @unknown default:
            cameraPermissionDenied = true
        }
    }

    private func mediaTileLabel(icon: String, text: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(Theme.gold)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.text(0.8))
        }
        .frame(maxWidth: .infinity, minHeight: 98)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5]))
                .foregroundStyle(Theme.gold.opacity(0.5))
        )
    }

    // MARK: Actions

    private func loadForEditing() {
        guard let e = editing else { return }
        title = e.title
        details = e.details
        media = MediaSelection(existingImageData: e.imageData, existingVideoFilename: e.videoFilename)
        mediaKind = e.mediaIsVideo ? .video : .photo
    }

    private func handlePickedVideo(at url: URL) {
        media.pickVideo(at: url)
        Task {
            if let poster = try? await MediaStore.posterFrame(for: url) {
                media.setPoster(poster, for: url)
            }
        }
    }

    private func removeMedia() {
        media.remove()
        pickerItem = nil
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }

        let decision = media.resolve()
        var imageData = decision.imageData
        let videoFilename: String?

        switch decision.video {
        case .none:
            videoFilename = nil
        case .keep(let filename):
            videoFilename = filename
        case .importNew(let sourceURL):
            do {
                videoFilename = try MediaStore.saveVideo(from: sourceURL)
            } catch {
                // Leave the exercise untouched rather than saving it
                // without the video the user picked.
                videoSaveFailed = true
                return
            }
            if imageData == nil, let videoFilename {
                // Save tapped before the async poster frame arrived.
                imageData = try? await MediaStore.posterFrame(for: MediaStore.url(for: videoFilename))
            }
        }

        if let old = decision.videoFilenameToDelete {
            MediaStore.deleteVideo(filename: old)
        }

        if let editing {
            editing.title = title
            editing.details = details
            editing.imageData = imageData
            editing.videoFilename = videoFilename
        } else {
            context.insert(
                Exercise(title: title, details: details, imageData: imageData, videoFilename: videoFilename)
            )
        }
        try? context.save()
        dismiss()
    }
}

/// File-based `Transferable` for videos picked via `PhotosPicker` — avoids
/// buffering the whole video into memory the way loading raw `Data` would.
private struct MovieFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

private extension View {
    func textFieldInput() -> some View {
        self
            .font(.system(size: 16))
            .foregroundStyle(Theme.text)
            .tint(Theme.gold)
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Theme.text(0.16), lineWidth: 1)
            )
    }
}

#Preview {
    AddExerciseView()
        .modelContainer(for: Exercise.self, inMemory: true)
}
