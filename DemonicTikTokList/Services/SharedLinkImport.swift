//
//  SharedLinkImport.swift
//  DemonicTikTokList
//

import Foundation

/// Fehler beim Hinzufügen eines Profils, das aus einer anderen App geteilt wurde.
nonisolated enum ProfileImportError: LocalizedError, Equatable, Sendable {
    case noLinkFound
    case alreadyInList(username: String)

    var errorDescription: String? {
        switch self {
        case .noLinkFound:
            return "Im geteilten Inhalt wurde kein TikTok-Link gefunden."
        case .alreadyInList(let username):
            return "@\(username) ist bereits in deiner Liste."
        }
    }
}

/// Wertet die URL aus, mit der die Share-Extension die App öffnet:
/// `demonictiktoklist://add?link=<geteilter Text>`.
nonisolated enum SharedLinkImport {
    static let scheme = "demonictiktoklist"

    /// Liefert den geteilten Text oder `nil`, wenn die URL kein Import-Aufruf ist.
    static func sharedText(from url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme,
              url.host?.lowercased() == "add",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let value = components.queryItems?.first(where: { $0.name == "link" })?.value else {
            return nil
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Sucht im geteilten Text den passenden Link. TikTok teilt Profile teils als reinen Link,
    /// teils als Satz mit Link. Bevorzugt werden Links, die TikTokURLParser akzeptiert; sonst
    /// wird der erste Link zurückgegeben, damit die Prüfung eine konkrete Fehlermeldung liefert.
    static func extractLink(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if (try? TikTokURLParser.parse(trimmed)) != nil {
            return trimmed
        }

        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        let links = detector.matches(in: trimmed, range: range)
            .compactMap(\.url)
            .filter { ["http", "https"].contains($0.scheme?.lowercased() ?? "") }
            .map(\.absoluteString)

        return links.first { (try? TikTokURLParser.parse($0)) != nil } ?? links.first
    }
}
