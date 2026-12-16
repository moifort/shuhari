import UIKit

extension UIImage {
    func resized(maxDimension: CGFloat) -> UIImage {
        let maxSide = max(size.width, size.height)
        // UIImage reports points. Both the upload contract and the renderer must use pixels.
        guard maxSide * scale > maxDimension else { return self }

        let ratio = maxDimension / maxSide
        let newSize = CGSize(
            width: max(1, (size.width * ratio).rounded()),
            height: max(1, (size.height * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    /// Resize then JPEG-encode to a base64 string (no data-URL prefix) — the shape the
    /// `analyzeImport` GraphQL mutation expects for photo sources.
    func jpegBase64(maxDimension: CGFloat = 1600, compressionQuality: CGFloat = 0.7) -> String? {
        resized(maxDimension: maxDimension)
            .jpegData(compressionQuality: compressionQuality)?
            .base64EncodedString()
    }
}
