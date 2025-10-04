//
//  ViewController.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseAuth

final class ViewController: UIViewController {

    private let emailLabel = UILabel()
    private let loginButton = UIButton(type: .system)
    private var authListener: AuthStateDidChangeListenerHandle?
    private let emailCacheKey = "EmailForSignIn"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        layoutUI()
        wireAuthListener()
        updateUI(for: Auth.auth().currentUser)
    }

    deinit {
        if let h = authListener { Auth.auth().removeStateDidChangeListener(h) }
    }

    private func layoutUI() {
        emailLabel.translatesAutoresizingMaskIntoConstraints = false
        emailLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        emailLabel.textAlignment = .center

        loginButton.translatesAutoresizingMaskIntoConstraints = false
        loginButton.setTitle("Log in with Email Link", for: .normal)
        loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)

        view.addSubview(emailLabel)
        view.addSubview(loginButton)

        NSLayoutConstraint.activate([
            emailLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            emailLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            emailLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            loginButton.topAnchor.constraint(equalTo: emailLabel.bottomAnchor, constant: 20),
            loginButton.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }

    private func wireAuthListener() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            self?.updateUI(for: user)
        }
    }

    private func updateUI(for user: User?) {
        if let user = user {
            emailLabel.text = "Signed in as: \(user.email ?? "(no email)")"
            loginButton.setTitle("Sign Out", for: .normal)
            loginButton.removeTarget(nil, action: nil, for: .allEvents)
            loginButton.addTarget(self, action: #selector(tapSignOut), for: .touchUpInside)
        } else {
            emailLabel.text = "Not signed in"
            loginButton.setTitle("Log in with Email Link", for: .normal)
            loginButton.removeTarget(nil, action: nil, for: .allEvents)
            loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)
        }
    }

    @objc private func tapLogin() {
        let alert = UIAlertController(title: "Magic Link Login",
                                      message: "Enter your email to receive a sign-in link.",
                                      preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "you@virginia.edu"
            tf.keyboardType = .emailAddress
            tf.autocapitalizationType = .none
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Send Link", style: .default, handler: { [weak self] _ in
            guard let self = self,
                  let email = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !email.isEmpty else { return }
            self.sendMagicLink(to: email)
        }))
        present(alert, animated: true)
    }

    @objc private func tapSignOut() {
        try? Auth.auth().signOut()
        updateUI(for: nil)
    }

    private func sendMagicLink(to email: String) {
        // Configure the action for passwordless sign-in.
        
        let action = ActionCodeSettings()
        action.handleCodeInApp = true
        action.url = URL(string: "https://hoofoundit.web.app/magic/index.html")! // <= note /index.html
        action.setIOSBundleID(Bundle.main.bundleIdentifier!)

        Auth.auth().sendSignInLink(toEmail: email, actionCodeSettings: action) { [weak self] error in
            if let error = error {
                self?.showToast("Failed to send link: \(error.localizedDescription)")
                return
            }
            // Cache the email for completing sign-in when the link returns
            UserDefaults.standard.set(email, forKey: self?.emailCacheKey ?? "EmailForSignIn")
            self?.showToast("Magic link sent to \(email). Open it on this device to finish sign-in.")
        }
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            alert.dismiss(animated: true)
        }
    }
}

