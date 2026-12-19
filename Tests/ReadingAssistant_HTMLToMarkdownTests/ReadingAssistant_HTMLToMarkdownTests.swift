import Foundation
import SwiftSoup
import Testing
@testable import ReadingAssistant_HTMLToMarkdown

struct TextExtractorTests {
    @Test func can_extract_image_nested_in_empty_anchor() throws {
        let document = try sampleDocument(fileName: "list_with_anchor_image")
        let markdown = try TextExtractor().markdownFromMainContent(document: document)

        #expect(markdown.contains("In the **Editor Preferences** dialog, scroll down to the **Privacy** category."))
        let expectedImageMarkdown = "\n   ![Privacy Category](https://dev.epicgames.com/community/api/documentation/image/d4ebea73-9743-401b-b14d-e04e60eb02cc?resizing_type=fit)"
        #expect(markdown.contains(expectedImageMarkdown))
    }
    
    @Test func can_extract_nested_list() throws {
        let document = try sampleDocument(fileName: "nested_lists")
        let markdown = try TextExtractor().markdownFromMainContent(document: document)

        print(markdown)
        let expectedNestedList = """
        - **Source** - Contains all of the source files for engine or game, including the engine source code, tools, gameplay classes, etc.\u{20}
          - **Engine** - Source files in the Engine directory are categorized into the following:\u{20}
            - **Developer** - Files used by both the editor and engine.
            - **Editor** - Files used by just the editor.
            - **Programs** - External tools used by the engine or editor.
        """
        #expect(markdown.contains("\n" + expectedNestedList))
    }
    
    @Test func can_read_dt_dd_element() throws {
        let document = try sampleDocument(fileName: "dt_dd_html_element")
        let markdown = try TextExtractor().markdownFromMainContent(document: document)
       
        #expect(markdown.contains("**Productivity**"))
        #expect(markdown.contains("**Safari Extensions**"))
    }
    
    @Test func can_read_text_from_li_element() throws {
        let document = try sampleDocument(fileName: "inline_list_item")
        let markdown = try TextExtractor().markdownFromMainContent(document: document)

        #expect(markdown.contains("Protect your brand and your customers quickly with an [App Service domain](https://example.com/articles/manage-custom-dns-buy-domain) and a [free managed certificate](https://example.com/articles/configure-ssl-certificate). Or, bring your domain and certificate to App Service."))
    }

    
    @Test func can_read_text_from_div_element() throws {
        let document = try sampleDocument(fileName: "div_text")
        let markdown = try TextExtractor().markdownFromMainContent(document: document)
       
        #expect(markdown.contains("Use Analytics to make informed decisions and enhance your game's success. Apply powerful engagement features and gather user behavior data on your experimental features, including core metrics analysis"))
        #expect(markdown.contains("core metrics analysis, [A/B testing](https://example.com/en-us/game-overrides/ab-testing), and targeted [push notifications](https://example.com/en-us/push-notifications)."))
        #expect(markdown.contains("Segment players using [Audiences](https://example.com/en-us/analytics/audiences/audiences), harness data-driven insights"))
    }
    
    @Test func fix_add_space_between_elements_on_list() throws {
        let document = try sampleDocument(fileName: "list_with_p_without_dots")
        let markdown = try TextExtractor().markdownFromMainContent(document: document)
       
        #expect(markdown.contains("What's New. Information about new features in each release of Unreal Engine."))
    }
    
/*
    @Test func removesNonArticleContent() throws {
        let markdown = try TextExtractor().markdownFromMainContent(document: sampleDocument())

        for excludedText in [
            "Site banner", "Site navigation", "Outside main content", "Site footer",
            "Related reading", "Extra resources", "Hidden content",
            "Screen reader hidden content", "Breadcrumb trail", "Newsletter form",
            "Subscribe", "Script content", ".fixture"
        ] {
            #expect(!markdown.contains(excludedText), "Unexpected content: \(excludedText)")
        }
    }

    @Test func canIncludeAsideContent() throws {
        let markdown = try TextExtractor().markdownFromMainContent(
            document: sampleDocument(),
            excludeAside: false
        )

        #expect(markdown.contains("Related reading"))
        #expect(markdown.contains("Extra resources"))
    }

    @Test func canExcludeImages() throws {
        let markdown = try TextExtractor().markdownFromMainContent(
            document: sampleDocument(),
            includeImages: false
        )

        #expect(!markdown.contains("!["))
        #expect(!markdown.contains("book.png"))
        #expect(markdown.contains("# Reading sample"))
    }

    @Test func leavesOriginalDocumentUnchanged() throws {
        let document = try sampleDocument()
        let originalHTML = try document.outerHtml()

        _ = try TextExtractor().markdownFromMainContent(
            document: document,
            includeImages: false
        )

        #expect(try document.outerHtml() == originalHTML)
    }

    @Test(arguments: [
        "<article><h1>Fallback title</h1><p>Fallback paragraph.</p></article>",
        "<h1>Fallback title</h1><p>Fallback paragraph.</p>"
    ])
    func fallsBackToArticleOrBody(html: String) throws {
        let document = try SwiftSoup.parse(html)
        let markdown = try TextExtractor().markdownFromMainContent(document: document)

        #expect(markdown.trimmingCharacters(in: .whitespacesAndNewlines) ==
            "# Fallback title\n\nFallback paragraph.")
    }
*/
    private func sampleDocument(fileName: String) throws -> SwiftSoup.Document {
        let url = try #require(
            Bundle.module.url(forResource: fileName, withExtension: "html"),
            "\(fileName).html must be included in the test target's resources."
        )
        let html = try String(contentsOf: url, encoding: .utf8)
        return try SwiftSoup.parse(html, "https://example.com/articles/sample")
    }
}

// Locate the test bundle when tests run in the app's host process.
