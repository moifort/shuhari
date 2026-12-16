import Foundation
import UIKit

/// A picture the app can draw: two signed links handed out by the server (the
/// picture and its thumbnail), or — debug fixtures only — a photo shipped in the
/// debug bundle. A signed link expires within a day, so a photo is never kept
/// longer than the screen that read it; the on-disk library cache keeps its links
/// only until the next refresh replaces them.
struct PhotoRef: Sendable, Hashable, Codable {
    var url: URL?
    var thumbnailURL: URL?
    /// The file name of a picture bundled in debug builds (`DebugFixtures/Photos`).
    var bundledName: String?

    init(url: URL?, thumbnailURL: URL?) {
        self.url = url
        self.thumbnailURL = thumbnailURL
    }

    init?(link url: String?, thumbnailLink thumbnailURL: String?) {
        guard let url, let full = URL(string: url) else { return nil }
        self.url = full
        self.thumbnailURL = thumbnailURL.flatMap(URL.init(string:)) ?? full
    }

    #if DEBUG
    /// A photo of the debug bundle, by file name without extension.
    static func bundled(_ name: String) -> PhotoRef {
        var photo = PhotoRef(url: nil, thumbnailURL: nil)
        photo.bundledName = name
        return photo
    }
    #endif
}

/// Where the picture a recipe is shown with comes from. The order is the server's
/// (`Recipe.cover`): the photo of the attempt it opens on, the photo the cook gave
/// the recipe, then a generated illustration — the only one labelled as such.
enum CoverSource: String, Sendable, Hashable, Codable {
    case attempt
    case recipe
    case illustration
}

/// A recipe's picture and where it comes from. `nil` wherever a cover is optional
/// means the recipe has none — the placeholder is drawn instead.
struct Cover: Sendable, Hashable, Codable {
    let source: CoverSource
    let photo: PhotoRef

    var isGenerated: Bool { source == .illustration }
}

/// A photo on its way to the server: the picture downscaled to 1600 px and its 480 px
/// thumbnail, both base64 JPEG — the server stores them as they are and only checks
/// their headers, so the phone does every resize.
struct PhotoUpload: Sendable, Hashable {
    let image: String
    let thumbnail: String

    static let fullEdge: CGFloat = 1600
    static let thumbnailEdge: CGFloat = 480

    /// nil when the picture cannot be encoded.
    init?(_ image: UIImage) {
        guard
            let full = Self.jpeg(image, edge: Self.fullEdge, quality: 0.8, byteLimit: 3 * 1024 * 1024),
            let small = Self.jpeg(image, edge: Self.thumbnailEdge, quality: 0.7, byteLimit: 400 * 1024)
        else { return nil }
        self.image = full.base64EncodedString()
        thumbnail = small.base64EncodedString()
    }

    /// Detailed textures can exceed the server's byte limit even at the right dimensions.
    private static func jpeg(_ image: UIImage, edge: CGFloat, quality: CGFloat, byteLimit: Int) -> Data? {
        let resized = image.resized(maxDimension: edge)
        for level in [quality, 0.6, 0.45] {
            if let data = resized.jpegData(compressionQuality: level), data.count <= byteLimit {
                return data
            }
        }
        return nil
    }
}
