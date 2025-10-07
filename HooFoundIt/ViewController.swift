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
    private let postLostItemButton = UIButton(type: .system)
    private let findLostItemButton = UIButton(type: .system)
    private let logoImageView = UIImageView()
    private let titleLabel = UILabel()
    private var authListener: AuthStateDidChangeListenerHandle?
    private let emailCacheKey = "EmailForSignIn"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.10755298256220258, green: 0.13179904939234063, blue: 0.32149043227687024, alpha: 1)
        layoutUI()
        wireAuthListener()
        updateUI(for: Auth.auth().currentUser)
    }

    deinit {
        if let h = authListener { Auth.auth().removeStateDidChangeListener(h) }
    }

    private func layoutUI() {
        // Setup title label
        titleLabel.text = "HooFoundIt"
        titleLabel.font = UIFont(name: "MarkerFelt-Wide", size: 40) ?? .systemFont(ofSize: 40, weight: .bold)
        titleLabel.textColor = .systemOrange
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup logo image view
        logoImageView.image = UIImage(named: "uva logo")
        logoImageView.contentMode = .scaleAspectFit
        logoImageView.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup email label
        emailLabel.translatesAutoresizingMaskIntoConstraints = false
        emailLabel.font = .systemFont(ofSize: 16, weight: .medium)
        emailLabel.textAlignment = .center
        emailLabel.textColor = .white

        // Setup login button
        loginButton.translatesAutoresizingMaskIntoConstraints = false
        loginButton.setTitle("Log in with Email Link", for: .normal)
        loginButton.backgroundColor = .systemOrange
        loginButton.setTitleColor(.white, for: .normal)
        loginButton.layer.cornerRadius = 8
        loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)
        
        // Setup post lost item button
        postLostItemButton.translatesAutoresizingMaskIntoConstraints = false
        postLostItemButton.setTitle("Post Lost Item", for: .normal)
        postLostItemButton.backgroundColor = .systemOrange
        postLostItemButton.setTitleColor(.white, for: .normal)
        postLostItemButton.layer.cornerRadius = 8
        postLostItemButton.addTarget(self, action: #selector(postLostItemTapped), for: .touchUpInside)
        
        // Setup find lost item button
        findLostItemButton.translatesAutoresizingMaskIntoConstraints = false
        findLostItemButton.setTitle("Find Lost Item", for: .normal)
        findLostItemButton.backgroundColor = .systemCyan
        findLostItemButton.setTitleColor(.white, for: .normal)
        findLostItemButton.layer.cornerRadius = 8
        findLostItemButton.addTarget(self, action: #selector(findLostItemTapped), for: .touchUpInside)

        view.addSubview(titleLabel)
        view.addSubview(logoImageView)
        view.addSubview(emailLabel)
        view.addSubview(loginButton)
        view.addSubview(postLostItemButton)
        view.addSubview(findLostItemButton)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            logoImageView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            logoImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            logoImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            logoImageView.heightAnchor.constraint(equalToConstant: 200),

            emailLabel.topAnchor.constraint(equalTo: logoImageView.bottomAnchor, constant: 30),
            emailLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            emailLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            loginButton.topAnchor.constraint(equalTo: emailLabel.bottomAnchor, constant: 20),
            loginButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            loginButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            loginButton.heightAnchor.constraint(equalToConstant: 50),
            
            postLostItemButton.topAnchor.constraint(equalTo: loginButton.bottomAnchor, constant: 20),
            postLostItemButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            postLostItemButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            postLostItemButton.heightAnchor.constraint(equalToConstant: 50),
            
            findLostItemButton.topAnchor.constraint(equalTo: postLostItemButton.bottomAnchor, constant: 12),
            findLostItemButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            findLostItemButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            findLostItemButton.heightAnchor.constraint(equalToConstant: 50)
        ])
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
            
            // Enable and style buttons for signed-in user
            postLostItemButton.isEnabled = true
            postLostItemButton.backgroundColor = .systemOrange
            postLostItemButton.alpha = 1.0
            
            findLostItemButton.isEnabled = true
            findLostItemButton.backgroundColor = .systemCyan
            findLostItemButton.alpha = 1.0
        } else {
            emailLabel.text = "Please sign in to continue"
            loginButton.setTitle("Log in with Email Link", for: .normal)
            loginButton.removeTarget(nil, action: nil, for: .allEvents)
            loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)
            
            // Disable and grey out buttons for signed-out user
            postLostItemButton.isEnabled = false
            postLostItemButton.backgroundColor = .systemGray4
            postLostItemButton.alpha = 0.6
            
            findLostItemButton.isEnabled = false
            findLostItemButton.backgroundColor = .systemGray4
            findLostItemButton.alpha = 0.6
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
    
    @objc private func postLostItemTapped() {
        let postItemVC = PostItemViewController()
        let navController = UINavigationController(rootViewController: postItemVC)
        present(navController, animated: true)
    }
    
    @objc private func findLostItemTapped() {
        let lostItemsVC = LostItemsViewController()
        let navController = UINavigationController(rootViewController: lostItemsVC)
        present(navController, animated: true)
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

