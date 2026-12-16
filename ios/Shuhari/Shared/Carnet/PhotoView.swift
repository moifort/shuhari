import SwiftUI
import UIKit

/// Decoded pictures, kept per link for the life of the process. A signed link
/// changes every few hours, so the cache never outlives the picture it names.
private final class PictureCache: @unchecked Sendable {
    static let shared = PictureCache()
    private let images = NSCache<NSURL, UIImage>()

    init() {
        images.countLimit = 200
        images.totalCostLimit = 64 * 1024 * 1024
    }

    func image(for url: URL) -> UIImage? { images.object(forKey: url as NSURL) }
    func store(_ image: UIImage, for url: URL) {
        let cost = image.cgImage.map { $0.height * $0.bytesPerRow } ?? 0
        images.setObject(image, forKey: url as NSURL, cost: cost)
    }

    func load(_ url: URL) async -> UIImage? {
        if let cached = image(for: url) { return cached }
        guard
            let (data, response) = try? await URLSession.shared.data(from: url),
            (response as? HTTPURLResponse)?.statusCode ?? 200 < 400,
            let image = UIImage(data: data)
        else { return nil }
        let decoded = await image.byPreparingForDisplay() ?? image
        store(decoded, for: url)
        return decoded
    }
}

/// A picture filling its frame — a signed photo link, or a debug-bundle photo — with
/// the paper-toned placeholder while it loads and when there is none. `thumbnail`
/// picks the small edition, which is what every row and tile draws.
struct PhotoView: View {
    let photo: PhotoRef?
    var thumbnail = false
    /// A symbol on the placeholder, e.g. the recipe's course: the empty frame still
    /// says what it stands for.
    var placeholderSymbol: String? = nil

    @State private var loaded: (url: URL, image: UIImage)?

    private var currentImage: UIImage? {
        guard let url else { return bundled }
        return loaded?.url == url ? loaded?.image : PictureCache.shared.image(for: url)
    }

    private var url: URL? { thumbnail ? (photo?.thumbnailURL ?? photo?.url) : photo?.url }

    var body: some View {
        Color.clear
            .overlay {
                if let image = currentImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else {
                    placeholder
                }
            }
            .clipped()
            .task(id: url) {
                loaded = nil
                guard let url, let image = await PictureCache.shared.load(url), !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.2)) { loaded = (url, image) }
            }
            .accessibilityHidden(true)
    }

    private var bundled: UIImage? {
        #if DEBUG
        guard let name = photo?.bundledName,
              let path = Bundle.main.path(forResource: name, ofType: "jpg")
        else { return nil }
        return UIImage(contentsOfFile: path)
        #else
        nil
        #endif
    }

    private var placeholder: some View {
        ZStack {
            Carnet.soft
            if let placeholderSymbol {
                Image(systemName: placeholderSymbol)
                    .font(.title2)
                    .foregroundStyle(Carnet.muted.opacity(0.6))
            }
        }
    }
}

struct GeneratedPhotoLabel: View {
    var body: some View {
        Label("Image générée", systemImage: "sparkles")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .glassEffect(.regular, in: .capsule)
            .accessibilityIdentifier("cover-illustration-mark")
    }
}

/// A recipe's cover — its photo, or the placeholder — with a discreet mark when the
/// picture is a generated illustration: an illustration is never passed off as a
/// photo of something cooked.
struct CoverView: View {
    let cover: Cover?
    var thumbnail = true
    var placeholderSymbol: String? = nil
    /// Where the generated image mark sits — tiles and heroes show it, a 78 pt row
    /// thumbnail is too small for words and shows a pictogram.
    var markStyle: MarkStyle = .label

    enum MarkStyle { case label, icon, none }

    var body: some View {
        PhotoView(photo: cover?.photo, thumbnail: thumbnail, placeholderSymbol: placeholderSymbol)
            .overlay(alignment: .bottomLeading) {
                if cover?.isGenerated == true {
                    mark.padding(8)
                }
            }
    }

    @ViewBuilder
    private var mark: some View {
        switch markStyle {
        case .label:
            GeneratedPhotoLabel()
        case .icon:
            Image(systemName: "sparkles")
                .font(.caption2.weight(.semibold))
                .padding(5)
                .glassEffect(.regular, in: .circle)
                .accessibilityLabel("Image générée")
        case .none:
            EmptyView()
        }
    }
}

/// The blurred wash of a photo behind a page's head — the library title, a page of
/// the flow — fading into the paper. Decorative: it says the notebook's mood, not
/// any one recipe.
struct Haze: View {
    let photo: PhotoRef?
    var height: CGFloat = 282

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        PhotoView(photo: photo, thumbnail: true)
            .blur(radius: 58, opaque: true)
            .saturation(colorScheme == .dark ? 1.33 : 1.6)
            .brightness(colorScheme == .dark ? -0.15 : 0)
            .scaleEffect(1.42)
            .opacity(colorScheme == .dark ? 0.91 : 0.55)
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .clipped()
            .mask(LinearGradient(colors: [.black, .black.opacity(0)], startPoint: UnitPoint(x: 0.5, y: 0.12), endPoint: .bottom))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Couvertures") {
    VStack(spacing: 16) {
        HStack(spacing: 14) {
            CoverView(cover: Cover(source: .attempt, photo: .bundled("carnet-sample-9501561")))
                .frame(height: 186).clipShape(.rect(cornerRadius: 20))
            CoverView(cover: Cover(source: .illustration, photo: .bundled("carnet-sample-5852247")))
                .frame(height: 186).clipShape(.rect(cornerRadius: 20))
        }
        CoverView(cover: nil, placeholderSymbol: "fork.knife")
            .frame(width: 78, height: 78).clipShape(.rect(cornerRadius: 20))
    }
    .padding()
    .background(Carnet.paper)
}
#endif

/// The public entry points have no notebook to draw from yet. Both use a
/// bundled editorial photograph, independent of the signed-in cook.
struct CarnetArtwork: View {
    let name: String

    var body: some View {
        Color.clear
            .overlay {
                if let image = UIImage(named: name) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .overlay {
                Rectangle().fill(.ultraThinMaterial)
                    .mask(LinearGradient(colors: [.clear, .black], startPoint: .center, endPoint: .bottom))
            }
            .overlay {
                LinearGradient(colors: [Carnet.paper.opacity(0), Carnet.paper], startPoint: .center, endPoint: .bottom)
            }
            .accessibilityHidden(true)
    }
}
