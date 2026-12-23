import Foundation

public enum SmartIcon {
    /// Lucide icon name and the folder-name words that lead to it.
    /// English, plus common Hindi, Spanish, French and German words.
    static let rules: [(symbol: String, words: String)] = [
        ("key-round", "cred creds credential credentials token tokens ssh pem confidential"),
        ("file-text", "document documents doc docs paper papers letter letters dokumente documentos दस्तावेज़"),
        ("download", "download downloads descargas telechargements"),
        ("monitor", "desktop escritorio bureau"),
        ("image", "photo photos picture pictures image images img gallery pics fotos bilder फोटो तस्वीरें"),
        ("scan", "screenshot screenshots screen capture captures"),
        ("film", "video videos movie movies film films footage reels वीडियो"),
        ("eighth-notes", "music audio song songs sound sounds podcast musica musique musik संगीत गाने"),
        ("code", "code dev src source programming repo repos github git scripts developer"),
        ("globe", "web website websites site sites www html frontend"),
        ("server", "server servers backend api apis database db deploy devops"),
        ("paintbrush", "design designs art artwork ui ux figma sketch illustration diseno"),
        ("type", "font fonts typography"),
        ("indian-rupee", "invoice invoices billing bill bills payment payments finance finances money budget salary gst facturas rechnungen factures"),
        ("percent", "tax taxes itr steuer impuestos"),
        ("chart-column", "report reports analytics stats statistics data sales marketing"),
        ("briefcase", "work office job client clients business company trabajo travail arbeit काम"),
        ("folder-kanban", "project projects proyectos projets projekte"),
        ("book-open", "book books ebook ebooks reading library libros livres bucher किताबें"),
        ("graduation-cap", "school college university study studies class classes course courses education exam exams homework assignment assignments पढ़ाई"),
        ("notebook-pen", "note notes journal diary notas notizen"),
        ("house", "home house family casa maison परिवार घर"),
        ("circle-user", "personal private profile me resume cv"),
        ("lock", "secret secrets secure security password passwords keys"),
        ("heart", "health medical fitness wedding favourite favorites favorite"),
        ("plane", "travel trip trips vacation holiday holidays tour viaje voyage reise यात्रा"),
        ("gamepad-2", "game games gaming juegos jeux spiele"),
        ("utensils", "food recipe recipes cooking kitchen"),
        ("shopping-cart", "shop shopping store orders order purchases ecommerce"),
        ("users", "team people hr staff employees customers contacts"),
        ("mail", "mail email emails inbox"),
        ("calendar", "calendar event events meeting meetings schedule"),
        ("archive", "archive archives old backup backups zip"),
        ("package", "release releases build builds dist package packages export exports output"),
        ("layers", "asset assets resources library mockups templates template"),
        ("flask-conical", "test tests testing lab labs experiment experiments research"),
        ("wrench", "tool tools utility utilities apps applications app"),
        ("trash", "trash junk temp tmp delete"),
        ("cloud", "cloud drive sync dropbox aws azure gcp"),
        ("sparkles", "ai ml prompts ideas inspiration"),
    ]

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Splits "clientInvoices_2026" into ["client", "invoices"].
    public static func tokens(_ name: String) -> [String] {
        var spaced = ""
        var previousWasLower = false
        for character in name {
            if previousWasLower && character.isUppercase { spaced.append(" ") }
            previousWasLower = character.isLowercase
            spaced.append(character)
        }
        let separators = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
            .union(.decimalDigits)
        return fold(spaced).components(separatedBy: separators).filter { !$0.isEmpty }
    }

    /// Returns nil when nothing in the name matches, so the folder stays plain.
    public static func icon(for name: String) -> String? {
        let parts = tokens(name)
        var best: (symbol: String, score: Int)?
        for rule in rules {
            let words = Set(rule.words.split(separator: " ").map { fold(String($0)) })
            var score = 0
            for (index, part) in parts.enumerated() where words.contains(part) {
                // The last word usually says what the folder holds.
                score = max(score, index == parts.count - 1 ? 2 : 1)
            }
            if score > (best?.score ?? 0) { best = (rule.symbol, score) }
        }
        return best?.symbol
    }

    public static var allIcons: [String] { rules.map(\.symbol) }
}

public enum WatchRules {
    static let ignored: Set<String> = [
        "node_modules", "build", "dist", "deriveddata", "vendor", "pods", "target", "__pycache__", "venv",
    ]
    static let packageExtensions: Set<String> = [
        "app", "bundle", "framework", "plugin", "photoslibrary", "xcodeproj", "xcworkspace",
        "rtfd", "pkg", "musiclibrary", "tvlibrary", "download",
    ]
    static let placeholders = ["untitled folder", "new folder"]

    /// False for hidden folders, packages, build output and folders not yet named.
    public static func shouldStyle(name: String) -> Bool {
        let lower = name.lowercased()
        if lower.isEmpty || lower.hasPrefix(".") { return false }
        if ignored.contains(lower) { return false }
        if placeholders.contains(where: { lower.hasPrefix($0) }) { return false }
        let ext = (lower as NSString).pathExtension
        return !packageExtensions.contains(ext)
    }
}
