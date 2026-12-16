import PhotosUI
import SwiftUI

/// The recipe's own photo in the edit sheet: what the recipe is shown with until a
/// cook brings a photo of its own. Picked from the library or taken on the spot,
/// downscaled on the phone, and stored at once — a photo is an upload, not a field
/// the sheet's "Enregistrer" sends. A generated illustration is never offered here:
/// it is not the cook's to edit.
struct RecipePhotoEditSection: View {
    let photo: PhotoRef?
    let onChange: (PhotoUpload?) async throws -> PhotoRef?

    @State private var shown: PhotoRef?
    @State private var item: PhotosPickerItem?
    @State private var isWorking = false
    @State private var showCamera = false
    @State private var error = ErrorPresenter()

    init(photo: PhotoRef?, onChange: @escaping (PhotoUpload?) async throws -> PhotoRef?) {
        self.photo = photo
        self.onChange = onChange
        _shown = State(initialValue: photo)
    }

    var body: some View {
        let pickerTitle = shown == nil ? "Choisir une photo" : "Changer la photo"
        Section {
            HStack(spacing: 14) {
                PhotoView(photo: shown, thumbnail: true, placeholderSymbol: "photo")
                    .frame(width: 64, height: 64)
                    .clipShape(.rect(cornerRadius: 14))
                    .overlay { if isWorking { ProgressView() } }
                    .accessibilityIdentifier("recipe-photo-thumbnail")

                VStack(alignment: .leading, spacing: 8) {
                    PhotosPicker(selection: $item, matching: .images) {
                        Label(pickerTitle, systemImage: "photo.on.rectangle")
                    }
                    .accessibilityIdentifier("recipe-photo-picker")
                    if CameraView.isAvailable {
                        Button("Prendre une photo", systemImage: "camera") { showCamera = true }
                            .accessibilityIdentifier("recipe-photo-camera")
                    }
                    if shown != nil {
                        Button("Retirer la photo", systemImage: "trash", role: .destructive) {
                            Task { await send(nil) }
                        }
                        .accessibilityIdentifier("recipe-photo-remove")
                    }
                }
                .buttonStyle(.borderless)
                .disabled(isWorking)
            }
        } header: {
            SectionTitle("Photo")
        } footer: {
            Text("La photo de ton dernier essai passe devant celle-ci.")
        }
        .onChange(of: item) { _, picked in
            guard let picked else { return }
            item = nil
            Task {
                guard let data = try? await picked.loadTransferable(type: Data.self) else { return }
                await attach(data)
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraShot(
                onCapture: { data in
                    showCamera = false
                    Task { await attach(data) }
                },
                onClose: { showCamera = false },
                showsFramingGuide: false
            )
        }
        .errorAlert(error)
    }

    private func attach(_ data: Data) async {
        isWorking = true
        let upload = await Task.detached(priority: .userInitiated) {
            UIImage(data: data).flatMap(PhotoUpload.init)
        }.value
        isWorking = false
        guard let upload else { return }
        await send(upload)
    }

    private func send(_ upload: PhotoUpload?) async {
        isWorking = true
        defer { isWorking = false }
        await error.run {
            shown = try await onChange(upload)
        }
    }
}

#if DEBUG
#Preview {
    Form {
        RecipePhotoEditSection(photo: .bundled("carnet-sample-5852247")) { _ in nil }
        RecipePhotoEditSection(photo: nil) { _ in nil }
    }
}
#endif
