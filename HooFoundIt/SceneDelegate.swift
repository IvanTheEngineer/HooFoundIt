//
//  SceneDelegate.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseAuth

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        handleIncoming(url: url)
    }

    // Optional: keep this if you later switch to Universal Links
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        if let url = userActivity.webpageURL { handleIncoming(url: url) }
    }

    private func handleIncoming(url: URL) {
        // If it's our custom scheme, extract the original HTTPS magic link from ?link=
        if url.scheme == "hoofoundit" {
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let link = components.queryItems?.first(where: { $0.name == "link" })?.value {
                completeSignIn(with: link)
                return
            }
        }

        // If someday you enable Universal Links, this also works:
        completeSignIn(with: url.absoluteString)
    }

    private func completeSignIn(with link: String) {
        guard Auth.auth().isSignIn(withEmailLink: link) else { return }

        let cachedEmail = UserDefaults.standard.string(forKey: "EmailForSignIn") ?? ""
        let emailToUse = cachedEmail.isEmpty ? promptForEmailSync() : cachedEmail

        Auth.auth().signIn(withEmail: emailToUse, link: link) { [weak self] result, error in
            if let error = error { self?.presentAlert(title: "Sign-in failed", message: error.localizedDescription); return }
            if !cachedEmail.isEmpty { UserDefaults.standard.removeObject(forKey: "EmailForSignIn") }
            self?.presentAlert(title: "Signed in", message: "Welcome \(result?.user.email ?? emailToUse)!")
        }
    }

    // Simple blocking prompt; replace with a nicer flow if you prefer
    private func promptForEmailSync() -> String {
        var email = ""
        let sema = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            let alert = UIAlertController(title: "Confirm Email",
                                          message: "Enter the email used for the magic link.",
                                          preferredStyle: .alert)
            alert.addTextField { tf in
                tf.keyboardType = .emailAddress
                tf.autocapitalizationType = .none
            }
            alert.addAction(UIAlertAction(title: "Continue", style: .default, handler: { _ in
                email = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                sema.signal()
            }))
            self.topVC()?.present(alert, animated: true)
        }
        sema.wait()
        return email
    }

    private func presentAlert(title: String, message: String) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self.topVC()?.present(alert, animated: true)
        }
    }

    private func topVC(base: UIViewController? = nil) -> UIViewController? {
        let baseVC = base ?? window?.rootViewController
        if let nav = baseVC as? UINavigationController { return topVC(base: nav.visibleViewController) }
        if let tab = baseVC as? UITabBarController { return topVC(base: tab.selectedViewController) }
        if let presented = baseVC?.presentedViewController { return topVC(base: presented) }
        return baseVC
    }
}
