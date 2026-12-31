//
//  SharedItemLoader.swift
//  DemonicShareExtension
//

import Foundation
import UniformTypeIdentifiers

/// Liest den geteilten Link aus dem Share Sheet und baut daraus die URL zum Öffnen der App.
///
/// Die eigentliche Prüfung des TikTok-Links passiert in der App, damit dort dieselben
/// Regeln wie beim manuellen Hinzufügen gelten.
nonisolated enum SharedItemLoader {
    static let appURLScheme = "demonictiktoklist"
    static let maxTextLength = 4000

    /// Bevorzugt einen geteilten Link. Teilt eine App nur Text, wird der erste Text mit Link genommen.
    static func firstSharedText(in items: [NSExtensionItem]) async -> String? {
        var textCandidates: [String] = []
        for item in items {
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                   let value = await loadString(from: provider, typeIdentifier: UTType.url.identifier) {
                    return value
                }
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                   let value = await loadString(from: provider, typeIdentifier: UTType.plainText.identifier) {
                    textCandidates.append(value)
                }
            }
            if let text = item.attributedContentText?.string, !text.isEmpty {
                textCandidates.append(text)
            }
        }
        return textCandidates.first(where: containsLink)
    }

    /// `demonictiktoklist://add?link=<geteilter Text, prozentkodiert>`
    static func appURL(forSharedText text: String) -> URL? {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTextLength))
        guard !trimmed.isEmpty else { return nil }
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "\(appURLScheme)://add?link=\(encoded)")
    }

    static func containsLink(_ text: String) -> Bool {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return false
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.firstMatch(in: text, range: range) != nil
    }

    private static func loadString(from provider: NSItemProvider, typeIdentifier: String) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                var result: String?
                if let url = item as? URL {
                    result = url.isFileURL ? nil : url.absoluteString
                } else if let string = item as? String {
                    result = string
                } else if let data = item as? Data {
                    result = String(data: data, encoding: .utf8)
                }
                continuation.resume(returning: result)
            }
        }
    }
}
