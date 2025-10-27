//
//  PostItemViewController.swift
//  HooFoundIt
//
//

import UIKit
import FirebaseAuth

final class PostItemViewController: UIViewController {

    // MARK: - Public delegate
    weak var delegate: PostItemViewControllerDelegate?

    // MARK: - UI
    private let scrollView = UIScrollView()
    private let contentView = UIView()

    private let titleTextField = UITextField()
    private let descriptionTextView = UITextView()
    private let locationTextField = UITextField()
    private let contactTextField = UITextField()

    private let titleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let locationLabel = UILabel()
    private let contactLabel = UILabel()

    private let submitButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    
    private let infoLabel = UILabel()
    private let loginPromptLabel = UILabel()
    
    private var authListener: AuthStateDidChangeListenerHandle?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupKeyboardObservers()
        wireAuthListener()

        // Dismiss keyboard on tap outside
        let tap = UITapGestureRecognizer(target: self, action: #selector(endEditing))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        
        title = "Post"
        
        updateUI(for: Auth.auth().currentUser)
    }

    deinit {
        if let h = authListener { Auth.auth().removeStateDidChangeListener(h) }
        NotificationCenter.default.removeObserver(self)
    }
    
    private func wireAuthListener() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            self?.updateUI(for: user)
        }
    }
    
    private func updateUI(for user: User?) {
        let isLoggedIn = user != nil
        
        // Enable/disable all input fields
        titleTextField.isEnabled = isLoggedIn
        descriptionTextView.isEditable = isLoggedIn
        locationTextField.isEnabled = isLoggedIn
        contactTextField.isEnabled = isLoggedIn
        
        // Enable/disable submit button
        submitButton.isEnabled = isLoggedIn
        submitButton.alpha = isLoggedIn ? 1.0 : 0.5
        
        // Show/hide login prompt
        loginPromptLabel.isHidden = isLoggedIn
        infoLabel.isHidden = !isLoggedIn
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = .systemBackground

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        // Info label
        infoLabel.text = "Report a lost item"
        infoLabel.font = .systemFont(ofSize: 17, weight: .medium)
        infoLabel.textColor = .secondaryLabel
        infoLabel.textAlignment = .center
        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(infoLabel)
        
        // Login prompt label
        loginPromptLabel.text = "Please log in to post a lost item"
        loginPromptLabel.font = .systemFont(ofSize: 17, weight: .medium)
        loginPromptLabel.textColor = .secondaryLabel
        loginPromptLabel.textAlignment = .center
        loginPromptLabel.numberOfLines = 0
        loginPromptLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(loginPromptLabel)

        // Labels with modern styling
        titleLabel.text = "Item Title *"
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = .label

        descriptionLabel.text = "Description *"
        descriptionLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        descriptionLabel.textColor = .label

        locationLabel.text = "Location Lost *"
        locationLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        locationLabel.textColor = .label

        contactLabel.text = "Contact Info"
        contactLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        contactLabel.textColor = .label

        [titleLabel, descriptionLabel, locationLabel, contactLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }

        // Fields with modern styling
        setupTextField(titleTextField, placeholder: "e.g., iPhone 15 Pro")
        setupTextField(locationTextField, placeholder: "e.g., Alderman Library")
        setupTextField(contactTextField, placeholder: "Email or phone number")

        // Description box with modern styling
        descriptionTextView.font = .systemFont(ofSize: 17)
        descriptionTextView.backgroundColor = .secondarySystemBackground
        descriptionTextView.layer.borderColor = UIColor.systemGray4.cgColor
        descriptionTextView.layer.borderWidth = 1.5
        descriptionTextView.layer.cornerRadius = 12
        descriptionTextView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        descriptionTextView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(descriptionTextView)

        // Buttons with modern styling
        submitButton.setTitle("Submit", for: .normal)
        submitButton.backgroundColor = .systemOrange
        submitButton.setTitleColor(.white, for: .normal)
        submitButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        submitButton.layer.cornerRadius = 14
        submitButton.addTarget(self, action: #selector(submitTapped), for: .touchUpInside)
        submitButton.translatesAutoresizingMaskIntoConstraints = false
        
        // Add shadow
        submitButton.layer.shadowColor = UIColor.orange.cgColor
        submitButton.layer.shadowOpacity = 0.3
        submitButton.layer.shadowRadius = 6
        submitButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        
        // Add press animation
        submitButton.addTarget(self, action: #selector(buttonPressed(_:)), for: [.touchDown, .touchDragEnter])
        submitButton.addTarget(self, action: #selector(buttonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchDragExit, .touchCancel])

        cancelButton.isHidden = true // Hidden since this is now a tab
        contentView.addSubview(submitButton)
        contentView.addSubview(cancelButton)

        // Layout
        NSLayoutConstraint.activate([
            // Scroll container
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),

            // Info label / Login prompt
            infoLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            infoLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            infoLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            
            loginPromptLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            loginPromptLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            loginPromptLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            
            // Title
            titleLabel.topAnchor.constraint(equalTo: infoLabel.bottomAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            titleTextField.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            titleTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            titleTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            titleTextField.heightAnchor.constraint(equalToConstant: 50),

            // Description
            descriptionLabel.topAnchor.constraint(equalTo: titleTextField.bottomAnchor, constant: 24),
            descriptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            descriptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            descriptionTextView.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 10),
            descriptionTextView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            descriptionTextView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            descriptionTextView.heightAnchor.constraint(equalToConstant: 120),

            // Location
            locationLabel.topAnchor.constraint(equalTo: descriptionTextView.bottomAnchor, constant: 24),
            locationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            locationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            locationTextField.topAnchor.constraint(equalTo: locationLabel.bottomAnchor, constant: 10),
            locationTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            locationTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            locationTextField.heightAnchor.constraint(equalToConstant: 50),

            // Contact
            contactLabel.topAnchor.constraint(equalTo: locationTextField.bottomAnchor, constant: 24),
            contactLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            contactLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            contactTextField.topAnchor.constraint(equalTo: contactLabel.bottomAnchor, constant: 10),
            contactTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            contactTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            contactTextField.heightAnchor.constraint(equalToConstant: 50),

            // Buttons
            submitButton.topAnchor.constraint(equalTo: contactTextField.bottomAnchor, constant: 36),
            submitButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            submitButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            submitButton.heightAnchor.constraint(equalToConstant: 56),
            submitButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -32)
        ])
    }

    private func setupTextField(_ textField: UITextField, placeholder: String) {
        textField.placeholder = placeholder
        textField.font = .systemFont(ofSize: 17)
        textField.backgroundColor = .secondarySystemBackground
        textField.borderStyle = .none
        textField.layer.borderColor = UIColor.systemGray4.cgColor
        textField.layer.borderWidth = 1.5
        textField.layer.cornerRadius = 12
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        textField.leftViewMode = .always
        textField.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(textField)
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

    // MARK: - Keyboard handling

    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillChangeFrame(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func keyboardWillChangeFrame(_ notification: Notification) {
        guard
            let userInfo = notification.userInfo,
            let endFrame = (userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect),
            let duration = (userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval),
            let curveRaw = (userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt)
        else { return }

        let kbFrame = view.convert(endFrame, from: nil)
        let overlap = max(0, view.bounds.maxY - kbFrame.origin.y)
        let bottomInset = max(0, overlap - view.safeAreaInsets.bottom)

        UIView.animate(withDuration: duration,
                       delay: 0,
                       options: UIView.AnimationOptions(rawValue: curveRaw << 16),
                       animations: {
            self.scrollView.contentInset.bottom = bottomInset
            if #available(iOS 13.0, *) {
                self.scrollView.verticalScrollIndicatorInsets.bottom = bottomInset
            } else {
                self.scrollView.scrollIndicatorInsets.bottom = bottomInset
            }
        })
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        UIView.animate(withDuration: 0.25) {
            self.scrollView.contentInset.bottom = 0
            if #available(iOS 13.0, *) {
                self.scrollView.verticalScrollIndicatorInsets.bottom = 0
            } else {
                self.scrollView.scrollIndicatorInsets.bottom = 0
            }
        }
    }

    // MARK: - Actions

    @objc private func submitTapped() {
        // Check authentication
        guard Auth.auth().currentUser != nil else {
            showAlert(title: "Not Logged In",
                      message: "Please log in to post a lost item.")
            return
        }
        
        // Validate required fields
        let title = titleTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let description = descriptionTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let location = locationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !title.isEmpty, !description.isEmpty, !location.isEmpty else {
            showAlert(title: "Missing Information",
                      message: "Please fill in all required fields (marked with *).")
            return
        }

        // Build a LostItem to hand back to the map
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let todayString = df.string(from: Date())

        let newItem = LostItem(
            title: title,
            description: description,
            location: location,
            date: todayString
        )

        // Add to shared manager
        LostItemsManager.shared.addItem(newItem)
        
        // Tell delegate (if we have one)
        delegate?.postItemViewController(self, didPostItem: newItem)

        // TODO: Save to backend (Firestore, etc.) later
        showAlert(title: "Success", message: "Your lost item has been posted!") { [weak self] in
            // Clear the form
            self?.titleTextField.text = ""
            self?.descriptionTextView.text = ""
            self?.locationTextField.text = ""
            self?.contactTextField.text = ""
        }
    }

    @objc private func cancelTapped() {
        // No longer needed in tab-based design
    }

    @objc private func endEditing() {
        view.endEditing(true)
    }

    private func showAlert(title: String, message: String, completion: (() -> Void)? = nil) {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion?() })
        present(ac, animated: true)
    }
}
