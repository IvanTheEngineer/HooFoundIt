//
//  ViewController.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

final class ProfileViewController: UIViewController {

    private let emailLabel = UILabel()
    private let loginButton = UIButton(type: .system)
    private let logoImageView = UIImageView()
    private let titleLabel = UILabel()
    private var authListener: AuthStateDidChangeListenerHandle?
    private let emailCacheKey = "EmailForSignIn"
    
    private let containerView = UIView()
    
    // My Posts section
    private let myPostsLabel = UILabel()
    private let tableView = UITableView()
    private var myPosts: [LostItem] = []
    private let db = Firestore.firestore()
    private var postsListener: ListenerRegistration?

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
        postsListener?.remove()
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
        
        // Setup My Posts section
        myPostsLabel.text = "My Posts"
        myPostsLabel.font = .systemFont(ofSize: 22, weight: .bold)
        myPostsLabel.textColor = .white
        myPostsLabel.translatesAutoresizingMaskIntoConstraints = false
        myPostsLabel.isHidden = true
        containerView.addSubview(myPostsLabel)
        
        // Setup table view
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "PostCell")
        tableView.isHidden = true
        tableView.rowHeight = 110
        tableView.separatorStyle = .none
        containerView.addSubview(tableView)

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
            loginButton.heightAnchor.constraint(equalToConstant: 56),
            
            myPostsLabel.topAnchor.constraint(equalTo: loginButton.bottomAnchor, constant: 40),
            myPostsLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            myPostsLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),
            
            tableView.topAnchor.constraint(equalTo: myPostsLabel.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -20)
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
            
            // Show My Posts section
            myPostsLabel.isHidden = false
            tableView.isHidden = false
            loadMyPosts(userID: user.uid)
        } else {
            emailLabel.text = "Please sign in to continue"
            loginButton.setTitle("Log in with Email Link", for: .normal)
            loginButton.removeTarget(nil, action: nil, for: .allEvents)
            loginButton.addTarget(self, action: #selector(tapLogin), for: .touchUpInside)
            
            // Hide My Posts section
            myPostsLabel.isHidden = true
            tableView.isHidden = true
            myPosts = []
            tableView.reloadData()
            postsListener?.remove()
        }
    }
    
    private func loadMyPosts(userID: String) {
        postsListener?.remove()
        
        postsListener = db.collection("lostItems")
            .whereField("userID", isEqualTo: userID)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("❌ Error fetching my posts: \(error.localizedDescription)")
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                self.myPosts = documents.compactMap { doc -> LostItem? in
                    let data = doc.data()
                    
                    guard let title = data["title"] as? String,
                          let description = data["description"] as? String,
                          let location = data["location"] as? String,
                          let date = data["date"] as? String else {
                        return nil
                    }
                    
                    let contact = data["contact"] as? String
                    let imageURL = data["imageURL"] as? String
                    let latitude = data["latitude"] as? Double
                    let longitude = data["longitude"] as? Double
                    
                    return LostItem(
                        title: title,
                        description: description,
                        location: location,
                        date: date,
                        contact: contact,
                        imageURL: imageURL,
                        documentID: doc.documentID,
                        latitude: latitude,
                        longitude: longitude
                    )
                }
                
                self.tableView.reloadData()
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

// MARK: - UITableViewDelegate, UITableViewDataSource
extension ProfileViewController: UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if myPosts.isEmpty {
            // Show empty state
            let emptyLabel = UILabel()
            emptyLabel.text = "No posts yet\nPost your first lost item!"
            emptyLabel.numberOfLines = 0
            emptyLabel.textAlignment = .center
            emptyLabel.textColor = .systemGray
            emptyLabel.font = .systemFont(ofSize: 16, weight: .medium)
            tableView.backgroundView = emptyLabel
        } else {
            tableView.backgroundView = nil
        }
        return myPosts.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "PostCell", for: indexPath)
        let item = myPosts[indexPath.row]
        
        // Clear existing subviews
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }
        
        // Create container view with gradient
        let containerView = UIView()
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.backgroundColor = UIColor(white: 1.0, alpha: 0.08)
        containerView.layer.cornerRadius = 16
        containerView.layer.borderWidth = 1
        containerView.layer.borderColor = UIColor.systemOrange.withAlphaComponent(0.3).cgColor
        cell.contentView.addSubview(containerView)
        
        // Thumbnail image view
        let thumbnailView = UIImageView()
        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.clipsToBounds = true
        thumbnailView.layer.cornerRadius = 12
        thumbnailView.backgroundColor = UIColor(white: 1.0, alpha: 0.05)
        containerView.addSubview(thumbnailView)
        
        // Load thumbnail if available
        if let imageURL = item.imageURL, let url = URL(string: imageURL) {
            URLSession.shared.dataTask(with: url) { data, _, _ in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        thumbnailView.image = image
                    }
                }
            }.resume()
        } else {
            thumbnailView.image = UIImage(systemName: "photo.fill")
            thumbnailView.tintColor = UIColor.systemGray3
            thumbnailView.contentMode = .scaleAspectFit
        }
        
        // Title label
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = item.title
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 1
        containerView.addSubview(titleLabel)
        
        // Location label with icon
        let locationStack = UIStackView()
        locationStack.translatesAutoresizingMaskIntoConstraints = false
        locationStack.axis = .horizontal
        locationStack.spacing = 4
        locationStack.alignment = .center
        
        let locationIcon = UIImageView(image: UIImage(systemName: "mappin.circle.fill"))
        locationIcon.tintColor = .systemOrange
        locationIcon.contentMode = .scaleAspectFit
        locationIcon.translatesAutoresizingMaskIntoConstraints = false
        locationIcon.widthAnchor.constraint(equalToConstant: 16).isActive = true
        locationIcon.heightAnchor.constraint(equalToConstant: 16).isActive = true
        
        let locationLabel = UILabel()
        locationLabel.text = item.location
        locationLabel.font = .systemFont(ofSize: 13, weight: .medium)
        locationLabel.textColor = .systemGray
        locationLabel.numberOfLines = 1
        
        locationStack.addArrangedSubview(locationIcon)
        locationStack.addArrangedSubview(locationLabel)
        containerView.addSubview(locationStack)
        
        // Date label with icon
        let dateStack = UIStackView()
        dateStack.translatesAutoresizingMaskIntoConstraints = false
        dateStack.axis = .horizontal
        dateStack.spacing = 4
        dateStack.alignment = .center
        
        let dateIcon = UIImageView(image: UIImage(systemName: "calendar"))
        dateIcon.tintColor = .systemGray
        dateIcon.contentMode = .scaleAspectFit
        dateIcon.translatesAutoresizingMaskIntoConstraints = false
        dateIcon.widthAnchor.constraint(equalToConstant: 14).isActive = true
        dateIcon.heightAnchor.constraint(equalToConstant: 14).isActive = true
        
        let dateLabel = UILabel()
        dateLabel.text = item.date
        dateLabel.font = .systemFont(ofSize: 13, weight: .regular)
        dateLabel.textColor = .systemGray
        
        dateStack.addArrangedSubview(dateIcon)
        dateStack.addArrangedSubview(dateLabel)
        containerView.addSubview(dateStack)
        
        // Edit button
        let editButton = UIButton(type: .system)
        editButton.translatesAutoresizingMaskIntoConstraints = false
        editButton.setImage(UIImage(systemName: "pencil.circle.fill"), for: .normal)
        editButton.tintColor = .systemBlue
        editButton.tag = indexPath.row
        editButton.addTarget(self, action: #selector(editButtonTapped(_:)), for: .touchUpInside)
        containerView.addSubview(editButton)
        
        // Delete button
        let deleteButton = UIButton(type: .system)
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.setImage(UIImage(systemName: "trash.circle.fill"), for: .normal)
        deleteButton.tintColor = .systemRed
        deleteButton.tag = indexPath.row
        deleteButton.addTarget(self, action: #selector(deleteButtonTapped(_:)), for: .touchUpInside)
        containerView.addSubview(deleteButton)
        
        // Layout constraints
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 8),
            containerView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
            containerView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
            containerView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -8),
            
            thumbnailView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            thumbnailView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            thumbnailView.widthAnchor.constraint(equalToConstant: 70),
            thumbnailView.heightAnchor.constraint(equalToConstant: 70),
            
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: thumbnailView.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: editButton.leadingAnchor, constant: -8),
            
            locationStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            locationStack.leadingAnchor.constraint(equalTo: thumbnailView.trailingAnchor, constant: 12),
            locationStack.trailingAnchor.constraint(lessThanOrEqualTo: editButton.leadingAnchor, constant: -8),
            
            dateStack.topAnchor.constraint(equalTo: locationStack.bottomAnchor, constant: 4),
            dateStack.leadingAnchor.constraint(equalTo: thumbnailView.trailingAnchor, constant: 12),
            
            editButton.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 8),
            editButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -8),
            editButton.widthAnchor.constraint(equalToConstant: 32),
            editButton.heightAnchor.constraint(equalToConstant: 32),
            
            deleteButton.topAnchor.constraint(equalTo: editButton.bottomAnchor, constant: 4),
            deleteButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -8),
            deleteButton.widthAnchor.constraint(equalToConstant: 32),
            deleteButton.heightAnchor.constraint(equalToConstant: 32)
        ])
        
        cell.backgroundColor = .clear
        cell.selectionStyle = .none
        
        return cell
    }
    
    @objc private func editButtonTapped(_ sender: UIButton) {
        let item = myPosts[sender.tag]
        openEditForm(for: item)
    }
    
    @objc private func deleteButtonTapped(_ sender: UIButton) {
        let item = myPosts[sender.tag]
        confirmDelete(item)
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        // Tapping the cell itself doesn't do anything - use the buttons
    }
    
    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        // Removed swipe actions - using buttons instead
        return nil
    }
    
    private func openEditForm(for item: LostItem) {
        let editVC = EditPostViewController(item: item)
        editVC.modalPresentationStyle = .fullScreen
        present(editVC, animated: true)
    }
    
    private func confirmDelete(_ item: LostItem) {
        let alert = UIAlertController(
            title: "Delete Post",
            message: "Are you sure you want to delete '\(item.title)'? This cannot be undone.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deletePost(item)
        })
        
        present(alert, animated: true)
    }
    
    private func deletePost(_ item: LostItem) {
        guard let docID = item.documentID else { return }
        
        db.collection("lostItems").document(docID).delete { [weak self] error in
            if let error = error {
                self?.showToast("Failed to delete: \(error.localizedDescription)")
            } else {
                self?.showToast("Post deleted successfully!")
                
                // Also delete the image from Storage if it exists
                if let imageURL = item.imageURL {
                    let storage = Storage.storage()
                    let storageRef = storage.reference(forURL: imageURL)
                    storageRef.delete { error in
                        if let error = error {
                            print("⚠️ Failed to delete image: \(error.localizedDescription)")
                        }
                    }
                }
            }
        }
    }
}

