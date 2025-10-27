//
//  ViewController.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseAuth

final class ProfileViewController: UIViewController {

    private let emailLabel = UILabel()
    private let loginButton = UIButton(type: .system)
    private let logoImageView = UIImageView()
    private let titleLabel = UILabel()
    private var authListener: AuthStateDidChangeListenerHandle?
    private let emailCacheKey = "EmailForSignIn"
    
    private let containerView = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.10755298256220258, green: 0.13179904939234063, blue: 0.32149043227687024, alpha: 1)
        title = "Profile"
        layoutUI()
        wireAuthListener()
        updateUI(for: Auth.auth().currentUser)
    }

    deinit {
        if let h = authListener { Auth.auth().removeStateDidChangeListener(h) }
    }

    private func layoutUI() {
        containerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(containerView)
        
        // Setup title label
        titleLabel.text = "HooFoundIt"
        titleLabel.font = UIFont(name: "MarkerFelt-Wide", size: 44) ?? .systemFont(ofSize: 44, weight: .bold)
        titleLabel.textColor = .systemOrange
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup logo image view with modern styling
        logoImageView.image = UIImage(named: "uva logo")
        logoImageView.contentMode = .scaleAspectFit
        logoImageView.translatesAutoresizingMaskIntoConstraints = false
        
        // Add subtle shadow to logo
        logoImageView.layer.shadowColor = UIColor.black.cgColor
        logoImageView.layer.shadowOpacity = 0.2
        logoImageView.layer.shadowRadius = 10
        logoImageView.layer.shadowOffset = CGSize(width: 0, height: 4)
        
        // Setup email label with modern styling
        emailLabel.translatesAutoresizingMaskIntoConstraints = false
        emailLabel.font = .systemFont(ofSize: 17, weight: .medium)
        emailLabel.textAlignment = .center
        emailLabel.textColor = .white
        emailLabel.numberOfLines = 0

        // Setup login button with modern styling
        loginButton.translatesAutoresizingMaskIntoConstraints = false
        loginButton.setTitle("Log in with Email Link", for: .normal)
        loginButton.backgroundColor = .systemOrange
        loginButton.setTitleColor(.white, for: .normal)
        loginButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        loginButton.layer.cornerRadius = 14
        loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)
        
        // Add shadow and modern styling
        loginButton.layer.shadowColor = UIColor.orange.cgColor
        loginButton.layer.shadowOpacity = 0.4
        loginButton.layer.shadowRadius = 8
        loginButton.layer.shadowOffset = CGSize(width: 0, height: 4)
        
        // Add subtle press animation
        loginButton.addTarget(self, action: #selector(buttonPressed(_:)), for: [.touchDown, .touchDragEnter])
        loginButton.addTarget(self, action: #selector(buttonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchDragExit, .touchCancel])

        containerView.addSubview(titleLabel)
        containerView.addSubview(logoImageView)
        containerView.addSubview(emailLabel)
        containerView.addSubview(loginButton)

        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 40),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),
            
            logoImageView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 30),
            logoImageView.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            logoImageView.widthAnchor.constraint(equalToConstant: 200),
            logoImageView.heightAnchor.constraint(equalToConstant: 180),

            emailLabel.topAnchor.constraint(equalTo: logoImageView.bottomAnchor, constant: 40),
            emailLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            emailLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),

            loginButton.topAnchor.constraint(equalTo: emailLabel.bottomAnchor, constant: 40),
            loginButton.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 32),
            loginButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -32),
            loginButton.heightAnchor.constraint(equalToConstant: 56)
        ])
    }
    
    @objc private func buttonPressed(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1) {
            sender.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        }
    }
    
    @objc private func buttonReleased(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1) {
            sender.transform = .identity
        }
    }

    private func wireAuthListener() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            self?.updateUI(for: user)
        }
    }

    private func updateUI(for user: User?) {
        if let user = user {
            emailLabel.text = "Welcome, \(user.email?.components(separatedBy: "@").first ?? "User")!"
            loginButton.setTitle("Sign Out", for: .normal)
            loginButton.removeTarget(nil, action: nil, for: .allEvents)
            loginButton.addTarget(self, action: #selector(tapSignOut), for: .touchUpInside)
        } else {
            emailLabel.text = "Please sign in to continue"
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
        action.url = URL(string: "https://hoofoundit.web.app/magic/index.html")!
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

