import SwiftUI
import UIKit

/// The Carnet palette — the notebook's paper, ink and accent, in its light and dark
/// editions. Every colour is dynamic: it follows the trait collection, so a screen
/// never asks which theme it is in. Values from the validated Carnet board.
enum Carnet {
    /// The page itself: warm off-white by day, warm charcoal by night.
    static let paper = dynamic(0xFBF9F2, 0x161614)
    /// Text and strong rules.
    static let ink = dynamic(0x243226, 0xFFFAF0)
    /// Secondary text — captions, field labels, metadata.
    static let muted = dynamic(0x6B6E62, 0xBCB9AF)
    /// The accent: a sage green by day, an apricot by night.
    static let accent = dynamic(0x485F34, 0xFFBE88)
    /// The background of the one primary action of a page (the bottom band).
    static let accentFill = dynamic(0x364B33, 0xFEC795)
    /// What reads on `accentFill`.
    static let onAccent = dynamic(0xFFFFFF, 0x2A1A0C)
    /// The stars and rating figures.
    static let rating = dynamic(0xB2561B, 0xFFC08D)
    /// Hairlines between rows.
    static let line = dynamic(0x341F0B, 0xFFFBEF, lightAlpha: 0.14, darkAlpha: 0.15)
    /// The rule under a section title.
    static let rule = dynamic(0x283223, 0xFCF9EB, lightAlpha: 0.22, darkAlpha: 0.28)
    /// A soft wash behind grouped content (cards, chips, version marks).
    static let soft = dynamic(0x66704D, 0xFFFFFF, lightAlpha: 0.07, darkAlpha: 0.06)
    /// A sheet a step above the paper.
    static let sheet = dynamic(0xF8F6EE, 0x232320)
    /// A selected row, an offer picked.
    static let highlight = dynamic(0xE6EADB, 0x573A27)
    /// Destructive text.
    static let bad = dynamic(0xB53827, 0xFF8C77)
    /// The heart.
    static let heart = Color(red: 0.89, green: 0.29, blue: 0.26)

    /// The serif the notebook is set in for its titles — Iowan Old Style, shipped with
    /// iOS. Scaled with Dynamic Type relative to `style`.
    static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("IowanOldStyle-Roman", size: size, relativeTo: style)
    }

    /// The page title (44 pt), a library title (48 pt) and a section title (29 pt).
    static let pageTitle = serif(44, relativeTo: .largeTitle)
    static let libraryTitle = serif(48, relativeTo: .largeTitle)
    static let sectionTitle = serif(29, relativeTo: .title)
    static let tileTitle = serif(22, relativeTo: .title2)

    /// Horizontal margin of a page.
    static let margin: CGFloat = 24

    static func dynamic(
        _ light: UInt32,
        _ dark: UInt32,
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkAlpha)
                : UIColor(hex: light, alpha: lightAlpha)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
