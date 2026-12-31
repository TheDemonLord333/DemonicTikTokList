//
//  ShareViewController.swift
//  DemonicShareExtension
//

import UIKit

/// Share-Extension: Nimmt einen in TikTok geteilten Profillink entgegen und übergibt ihn
/// über das URL-Scheme `demonictiktoklist://` an die App, die das Profil prüft und hinzufügt.
final class ShareViewController: UIViewController {
    private let spinner = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    private var didStart = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.027, green: 0.027, blue: 0.045, alpha: 0.97)

        spinner.color = UIColor(red: 0.345, green: 0.396, blue: 0.949, alpha: 1)
        spinner.startAnimating()

        statusLabel.text = "Profil wird an Demonic TikTok List übergeben …"
        statusLabel.textColor = .white
        statusLabel.font = .preferredFont(forTextStyle: .headline)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [spinner, statusLabel])
        stack.axis = .vertical
        stack.spacing = 16
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didStart else { return }
        didStart = true
        Task { await forwardSharedContent() }
    }

    private func forwardSharedContent() async {
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        guard let text = await SharedItemLoader.firstSharedText(in: items),
              let appURL = SharedItemLoader.appURL(forSharedText: text) else {
            showFailure(
                title: "Kein Link gefunden",
                message: "Im geteilten Inhalt wurde kein TikTok-Profillink gefunden."
            )
            return
        }

        openContainingApp(appURL) { [weak self] opened in
            guard let self else { return }
            if opened {
                self.extensionContext?.completeRequest(returningItems: nil)
            } else {
                UIPasteboard.general.string = text
                self.showFailure(
                    title: "App konnte nicht geöffnet werden",
                    message: "Der Link wurde kopiert. Öffne Demonic TikTok List und füge ihn über + ein."
                )
            }
        }
    }

    /// iOS bietet Share-Extensions keine offizielle Schnittstelle zum Öffnen der eigenen App.
    /// Üblich ist der Weg über die Responder-Kette bis zur `UIApplication`; der Aufruf erfolgt
    /// dynamisch, da `open(_:options:completionHandler:)` in Extensions nicht direkt verfügbar ist.
    /// Findet sich kein passender Responder, meldet die Methode `false`.
    private func openContainingApp(_ url: URL, completion: @escaping (Bool) -> Void) {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication, application.responds(to: selector) {
                typealias OpenURLFunction = @convention(c) (
                    NSObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?
                ) -> Void
                let openURL = unsafeBitCast(application.method(for: selector), to: OpenURLFunction.self)
                let handler: @convention(block) (Bool) -> Void = { success in
                    DispatchQueue.main.async { completion(success) }
                }
                openURL(application, selector, url as NSURL, NSDictionary(), handler)
                return
            }
            responder = current.next
        }
        completion(false)
    }

    private func showFailure(title: String, message: String) {
        spinner.stopAnimating()
        statusLabel.text = title
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        present(alert, animated: true)
    }
}
