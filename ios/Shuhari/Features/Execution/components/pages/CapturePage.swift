import PhotosUI
import SwiftUI

/// Everything the cook has to say about the displayed version, in one page: a 5-star
/// rating, the change they made while cooking, what they would like improved, a photo
/// of the result, and the tips worth keeping. Each field is optional and what is
/// filled decides what happens — the flow routes, the page only collects. Validation
/// stays pinned at the bottom; the flow provides the close button.
struct CapturePage: View {
    var identity: RecipeIdentity? = nil
    let isSaving: Bool
    /// Emits the whole form in one value: five fields is past the point where a
    /// positional closure can be read at the call site.
    let onSave: (Capture) -> Void

    /// What the form collected. Every field is optional, and the combination is what
    /// the flow routes on — a change and an improvement written together chain two
    /// versions, the one that was eaten and the one to try next.
    struct Capture: Sendable {
        var rating: Int?
        /// What the cook already changed and already ate, in their own words.
        var change = ""
        /// What they would like improved next — the remark that asks for a version.
        var remarks = ""
        var tips = ""
        var photo: PhotoUpload?
    }

    /// The photo, kept both decoded (for the thumbnail) and encoded (payload).
    private struct LoadedPhoto {
        let image: UIImage
        let upload: PhotoUpload
    }

    @State private var rating: Int?
    @State private var change: String = ""
    @State private var remarks: String = ""
    @State private var tips: String = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: LoadedPhoto?
    @State private var isLoadingPhoto = false
    @State private var showCamera = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle(title: "Noter l’essai")
                identity
                StarRating(selection: $rating)
                note("Changement", prompt: "Qu’as-tu changé cette fois-ci ?", value: $change, id: "change-field")
                note("Amélioration", prompt: "Un goût, une texture à améliorer…", value: $remarks, id: "remarks-field")
                photoRow
                note("Conseils", prompt: "Une astuce à retenir…", value: $tips, id: "tips-field")
            }
            .padding(.horizontal, Carnet.margin)
            .padding(.bottom, 16)
        }
        .carnetPage()
        .scrollDismissesKeyboard(.interactively)
        .navigationBarTitleDisplayMode(.inline)
        .bandAction(
            "Valider",
            systemImage: "checkmark",
            isRunning: isSaving,
            isEnabled: hasSomethingToSay && !isLoadingPhoto,
            identifier: "save-attempt-button"
        ) {
            onSave(
                Capture(
                    rating: rating,
                    change: trimmed(change),
                    remarks: trimmed(remarks),
                    tips: trimmed(tips),
                    photo: photo?.upload
                )
            )
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task { await pickFromLibrary(item) }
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
    }

    private func note(_ title: String, prompt: String, value: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            BlockHeader(title: title)
            TextField(prompt, text: value, axis: .vertical)
                .lineLimit(3...20)
                .accessibilityLabel(title)
                .accessibilityIdentifier(id)
        }
    }

    /// An empty form has nothing to send: a photo alone says nothing either, it
    /// illustrates a cook that has to be rated to exist.
    private var hasSomethingToSay: Bool {
        rating != nil || !trimmed(change).isEmpty || !trimmed(remarks).isEmpty
            || !trimmed(tips).isEmpty
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Photo

    /// One photo — the attempt keeps one — with two ways in: the library, or the
    /// camera right there, since the plate is in front of the cook when the form
    /// opens. Removing it puts both entries back.
    private var photoRow: some View {
        HStack(spacing: Theme.Spacing.m) {
            if let photo {
                thumbnail(photo)
            } else if isLoadingPhoto {
                PhotoSlot { ProgressView() }
            } else {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("Ajouter une photo", systemImage: "photo.on.rectangle")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("photo-picker")
                .accessibilityLabel("Choisir une photo")

                // Absent from the simulator, which has no camera to open.
                if CameraView.isAvailable {
                    Button { showCamera = true } label: {
                        PhotoSlot {
                            Image(systemName: "camera")
                                .font(.title3)
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("photo-camera")
                    .accessibilityLabel("Prendre une photo")
                }
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
    }

    private func thumbnail(_ photo: LoadedPhoto) -> some View {
        Image(uiImage: photo.image)
            .resizable()
            .scaledToFill()
            .frame(width: 72, height: 72)
            .clipShape(.rect(cornerRadius: Theme.Radius.control))
            .overlay(alignment: .topTrailing) {
                Button { self.photo = nil } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.6))
                        .padding(3)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("photo-remove")
                .accessibilityLabel("Retirer la photo")
            }
            .accessibilityIdentifier("attempt-photo")
    }

    private func pickFromLibrary(_ item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        await attach(data)
    }

    /// Downscale and JPEG-encode off the main actor — the picture and its thumbnail —
    /// so the full-resolution shot never leaves the phone as is. A shot that fails to
    /// decode leaves the previous photo alone.
    private func attach(_ data: Data) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        let loaded = await Task.detached(priority: .userInitiated) { () -> (UIImage, PhotoUpload)? in
            guard let image = UIImage(data: data), let upload = PhotoUpload(image) else { return nil }
            return (image.resized(maxDimension: PhotoUpload.thumbnailEdge), upload)
        }.value
        guard let loaded else { return }
        photo = LoadedPhoto(image: loaded.0, upload: loaded.1)
    }
}

/// The empty square a photo goes in — what fills it says which way in it is.
/// `nonisolated` because the photo picker builds its label outside the main actor —
/// the slot holds a view and touches nothing isolated.
private nonisolated struct PhotoSlot<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.control)
            .fill(Color(.systemFill))
            .frame(width: 72, height: 72)
            .overlay(content)
    }
}

#Preview {
    NavigationStack {
        CapturePage(isSaving: false, onSave: { _ in })
    }
}
