import AVFoundation
import CoreTransferable
import PhotosUI
import PomoCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Add (or edit) an exercise: title, description, optional photo/video.
struct AddExerciseView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var editing: Exercise? = nil

    private enum MediaKind { case photo, video }

    @State private var title = ""
    @State private var details = ""
    @State private var mediaKind: MediaKind = .photo  // only filters the picker/camera
    @State private var media = MediaSelection()
    @State private var pickerItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var cameraUnavailable = false
    @State private var cameraPermissionDenied = false
    @State private var isSaving = false
    @State private var previewImage: UIImage?
    @State private var videoSaveFailed = false
    @State private var exerciseSaveFailed = false
    @State private var didLoad = false

    private var canSave: Bool {
        ExerciseSaver.canSave(title: title)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    field(label: "TITLE") {
                        TextField(
                            "", text: $title,
                            prompt:
                                Text("e.g. Wall Sit").foregroundStyle(Theme.text(0.5))
                        )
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
                                    Button {
                                        removeMedia()
                                    } label: {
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
                    Button("Cancel") {
                        // Clearing the selection makes a still-loading video
                        // see itself superseded and delete its own temp copy.
                        pickerItem = nil
                        discardTemporaryFiles()
                        dismiss()
                    }
                    // A save in flight would otherwise still land after Cancel.
                    .disabled(isSaving)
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
                        let data = try? await newItem.loadTransferable(type: Data.self)
                        guard pickerItem == newItem else { return }
                        if let data { media.pickPhoto(data) }
                    case .video:
                        let movie = try? await newItem.loadTransferable(type: MovieFile.self)
                        guard pickerItem == newItem else {
                            // Superseded: its temporary copy will never be used.
                            if let movie { try? FileManager.default.removeItem(at: movie.url) }
                            return
                        }
                        if let movie { handlePickedVideo(at: movie.url) }
                    }
                    // Clear the selection so picking the same item again
                    // still triggers a load.
                    pickerItem = nil
                }
            }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraCapture(mode: mediaKind == .photo ? .photo : .video) { result in
                    showingCamera = false
                    pickerItem = nil  // supersedes any library load still in flight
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
            // Swiping the sheet away would skip temporary-file cleanup and
            // silently lose a picked video; require Cancel/Save instead.
            .interactiveDismissDisabled(!media.temporaryFiles.isEmpty)
            .alert("Couldn't save exercise", isPresented: $exerciseSaveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your changes weren't saved. Please try again.")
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
        } label: {
            mediaTileLabel(icon: icon, text: text)
        }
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

    /// Runs once: `onAppear` can fire again when the camera's full-screen
    /// cover closes, which would otherwise reset the media just captured.
    private func loadForEditing() {
        guard !didLoad else { return }
        didLoad = true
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

        do {
            try await ExerciseSaver(files: MediaStoreFiles()).save(
                title: title, details: details, media: media,
                editing: editing, into: context
            )
            dismiss()
        } catch ExerciseSaver.SaveError.videoImportFailed {
            videoSaveFailed = true
        } catch {
            exerciseSaveFailed = true
        }
    }

    private func discardTemporaryFiles() {
        let files = MediaStoreFiles()
        media.temporaryFiles.forEach(files.deleteTemporaryFile(at:))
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

extension View {
    fileprivate func textFieldInput() -> some View {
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
