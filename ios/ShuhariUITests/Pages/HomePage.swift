import XCTest

@MainActor
struct HomePage {
    let app: XCUIApplication
    let title: String

    @discardableResult
    func verify() throws -> Self {
        // The library draws its own serif title — the navigation bar is hidden.
        try app.staticTexts["library-title"].waitOrFail()
        return self
    }

    func verifyRecipeVisible(_ title: String) throws {
        let predicate = NSPredicate(format: "label CONTAINS %@", title)
        let match = app.staticTexts.matching(predicate).firstMatch
        if !match.waitForExistence(timeout: 5) {
            try app.buttons.matching(predicate).firstMatch.waitOrFail(timeout: 3, "'\(title)' not found on home")
        }
    }

    @discardableResult
    func openRecipe(_ title: String) throws -> RecipeDetailPage {
        let predicate = NSPredicate(format: "label CONTAINS %@", title)
        try app.buttons.matching(predicate).firstMatch.tapOrFail()
        return RecipeDetailPage(app: app)
    }

    func openSettings() throws {
        try app.buttons["home-settings-button"].tapOrFail()
    }
}
