//
//  PostItemViewController.swift
//  HooFoundIt
//
//

import UIKit
import FirebaseAuth
import FirebaseStorage
import FirebaseFirestore
import Photos
import GooglePlaces
import CoreLocation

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
    private let imageLabel = UILabel()

    private let submitButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    
    private let infoLabel = UILabel()
    private let loginPromptLabel = UILabel()
    
    // Image picker - support multiple images
    private let imagesScrollView = UIScrollView()
    private let imagesStackView = UIStackView()
    private let addImageButton = UIButton(type: .system)
    private var selectedImages: [UIImage] = []
    private let maxImages = 5
    private var imagesScrollViewHeightConstraint: NSLayoutConstraint!
    
    private var authListener: AuthStateDidChangeListenerHandle?
    private let storage = Storage.storage()
    private let db = Firestore.firestore()
    
    // Google Places
    private var selectedPlaceName: String?
    private var selectedLatitude: Double?
    private var selectedLongitude: Double?
    
    // Location Manager
    private let locationManager = CLLocationManager()
    private var currentLocationButton: UIButton!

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

        imageLabel.text = "Add Image (Optional)"
        imageLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        imageLabel.textColor = .label

        [titleLabel, descriptionLabel, locationLabel, contactLabel, imageLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }

        // Fields with modern styling
        setupTextField(titleTextField, placeholder: "e.g., iPhone 15 Pro")
        setupLocationField() // Special setup for location with Places Autocomplete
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

        // Image picker UI
        setupImagePickerUI()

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
            contactLabel.topAnchor.constraint(equalTo: currentLocationButton.bottomAnchor, constant: 16),
            contactLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            contactLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            contactTextField.topAnchor.constraint(equalTo: contactLabel.bottomAnchor, constant: 10),
            contactTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            contactTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            contactTextField.heightAnchor.constraint(equalToConstant: 50),

            // Image
            imageLabel.topAnchor.constraint(equalTo: contactTextField.bottomAnchor, constant: 24),
            imageLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            imageLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            imagesScrollView.topAnchor.constraint(equalTo: imageLabel.bottomAnchor, constant: 10),
            imagesScrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            imagesScrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            
            imagesStackView.topAnchor.constraint(equalTo: imagesScrollView.topAnchor),
            imagesStackView.leadingAnchor.constraint(equalTo: imagesScrollView.leadingAnchor),
            imagesStackView.trailingAnchor.constraint(equalTo: imagesScrollView.trailingAnchor),
            imagesStackView.bottomAnchor.constraint(equalTo: imagesScrollView.bottomAnchor),
            imagesStackView.heightAnchor.constraint(equalTo: imagesScrollView.heightAnchor),

            addImageButton.topAnchor.constraint(equalTo: imagesScrollView.bottomAnchor, constant: 10),
            addImageButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            addImageButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            addImageButton.heightAnchor.constraint(equalToConstant: 50),

            // Buttons
            submitButton.topAnchor.constraint(equalTo: addImageButton.bottomAnchor, constant: 36),
            submitButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            submitButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            submitButton.heightAnchor.constraint(equalToConstant: 56),
            submitButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -32)
        ])
        
        // Set up images scroll view height constraint (start at 0 when no images)
        imagesScrollViewHeightConstraint = imagesScrollView.heightAnchor.constraint(equalToConstant: 0)
        imagesScrollViewHeightConstraint.isActive = true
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
    
    private func setupLocationField() {
        locationTextField.placeholder = "Tap to search location 📍"
        locationTextField.font = .systemFont(ofSize: 17)
        locationTextField.backgroundColor = .secondarySystemBackground
        locationTextField.borderStyle = .none
        locationTextField.layer.borderColor = UIColor.systemGray4.cgColor
        locationTextField.layer.borderWidth = 1.5
        locationTextField.layer.cornerRadius = 12
        locationTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        locationTextField.leftViewMode = .always
        locationTextField.translatesAutoresizingMaskIntoConstraints = false
        
        // Make it read-only and tappable
        locationTextField.isUserInteractionEnabled = true
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(openPlacesPicker))
        locationTextField.addGestureRecognizer(tapGesture)
        
        // Add a search icon on the right
        let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        searchIcon.tintColor = .systemOrange
        searchIcon.contentMode = .scaleAspectFit
        let iconContainer = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 30))
        searchIcon.frame = CGRect(x: 10, y: 5, width: 20, height: 20)
        iconContainer.addSubview(searchIcon)
        locationTextField.rightView = iconContainer
        locationTextField.rightViewMode = .always
        
        contentView.addSubview(locationTextField)
        
        // Add "Use Current Location" button
        currentLocationButton = UIButton(type: .system)
        currentLocationButton.setTitle("📍 Use Current Location", for: .normal)
        currentLocationButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        currentLocationButton.setTitleColor(.systemBlue, for: .normal)
        currentLocationButton.addTarget(self, action: #selector(useCurrentLocation), for: .touchUpInside)
        currentLocationButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(currentLocationButton)
        
        NSLayoutConstraint.activate([
            currentLocationButton.topAnchor.constraint(equalTo: locationTextField.bottomAnchor, constant: 8),
            currentLocationButton.leadingAnchor.constraint(equalTo: locationTextField.leadingAnchor),
            currentLocationButton.heightAnchor.constraint(equalToConstant: 30)
        ])
        
        // Setup location manager
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    @objc private func openPlacesPicker() {
        guard locationTextField.isEnabled else { return }
        
        let autocompleteController = GMSAutocompleteViewController()
        autocompleteController.delegate = self
        
        // Customize appearance
        let fields: GMSPlaceField = [.name, .formattedAddress, .coordinate]
        autocompleteController.placeFields = fields
        
        present(autocompleteController, animated: true)
    }
    
    private func setupImagePickerUI() {
        // Horizontal scroll view for multiple images
        imagesScrollView.showsHorizontalScrollIndicator = false
        imagesScrollView.isHidden = true
        imagesScrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imagesScrollView)
        
        // Stack view to hold image thumbnails
        imagesStackView.axis = .horizontal
        imagesStackView.spacing = 12
        imagesStackView.alignment = .center
        imagesStackView.translatesAutoresizingMaskIntoConstraints = false
        imagesScrollView.addSubview(imagesStackView)
        
        // Add image button
        addImageButton.setTitle("📷 Add Photo", for: .normal)
        addImageButton.setTitleColor(.systemOrange, for: .normal)
        addImageButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        addImageButton.backgroundColor = .secondarySystemBackground
        addImageButton.layer.borderColor = UIColor.systemOrange.cgColor
        addImageButton.layer.borderWidth = 1.5
        addImageButton.layer.cornerRadius = 12
        addImageButton.addTarget(self, action: #selector(addImageTapped), for: .touchUpInside)
        addImageButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(addImageButton)
        
        // Constraints for image picker UI will be added to the main NSLayoutConstraint.activate call
    }
    
    private func updateImagesDisplay() {
        // Clear existing thumbnails
        imagesStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        // Add thumbnails for each selected image
        for (index, image) in selectedImages.enumerated() {
            let container = UIView()
            container.translatesAutoresizingMaskIntoConstraints = false
            
            let imageView = UIImageView(image: image)
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.layer.cornerRadius = 8
            imageView.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(imageView)
            
            // Remove button
            let removeButton = UIButton(type: .system)
            removeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
            removeButton.tintColor = .systemRed
            removeButton.backgroundColor = .white
            removeButton.layer.cornerRadius = 12
            removeButton.tag = index
            removeButton.addTarget(self, action: #selector(removeImage(_:)), for: .touchUpInside)
            removeButton.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(removeButton)
            
            // First image badge
            if index == 0 {
                let badge = UILabel()
                badge.text = "Preview"
                badge.font = .systemFont(ofSize: 10, weight: .semibold)
                badge.textColor = .white
                badge.backgroundColor = .systemOrange
                badge.textAlignment = .center
                badge.layer.cornerRadius = 4
                badge.clipsToBounds = true
                badge.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(badge)
                
                NSLayoutConstraint.activate([
                    badge.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
                    badge.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
                    badge.widthAnchor.constraint(equalToConstant: 55),
                    badge.heightAnchor.constraint(equalToConstant: 16)
                ])
            }
            
            NSLayoutConstraint.activate([
                imageView.topAnchor.constraint(equalTo: container.topAnchor),
                imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                imageView.widthAnchor.constraint(equalToConstant: 100),
                imageView.heightAnchor.constraint(equalToConstant: 100),
                
                removeButton.topAnchor.constraint(equalTo: container.topAnchor, constant: -8),
                removeButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: 8),
                removeButton.widthAnchor.constraint(equalToConstant: 24),
                removeButton.heightAnchor.constraint(equalToConstant: 24)
            ])
            
            imagesStackView.addArrangedSubview(container)
        }
        
        // Show/hide scroll view based on whether we have images
        let hasImages = !selectedImages.isEmpty
        imagesScrollView.isHidden = !hasImages
        
        // Animate height change
        UIView.animate(withDuration: 0.3) {
            self.imagesScrollViewHeightConstraint.constant = hasImages ? 100 : 0
            self.view.layoutIfNeeded()
        }
        
        // Update button text
        if selectedImages.count >= maxImages {
            addImageButton.setTitle("📷 Max \(maxImages) Photos", for: .normal)
            addImageButton.isEnabled = false
            addImageButton.alpha = 0.5
        } else {
            addImageButton.setTitle("📷 Add Photo (\(selectedImages.count)/\(maxImages))", for: .normal)
            addImageButton.isEnabled = true
            addImageButton.alpha = 1.0
        }
    }
    
    @objc private func removeImage(_ sender: UIButton) {
        let index = sender.tag
        guard index < selectedImages.count else { return }
        selectedImages.remove(at: index)
        updateImagesDisplay()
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
        guard let user = Auth.auth().currentUser else {
            showAlert(title: "Not Logged In",
                      message: "Please log in to post a lost item.")
            return
        }
        
        // Debug: Print auth token info
        user.getIDToken { token, error in
            if let token = token {
                print("🔑 Auth token exists (length: \(token.count))")
            } else if let error = error {
                print("❌ Auth token error: \(error.localizedDescription)")
            }
        }
        
        // Validate required fields
        let title = titleTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let description = descriptionTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let location = locationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let contact = contactTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !title.isEmpty, !description.isEmpty, !location.isEmpty else {
            showAlert(title: "Missing Information",
                      message: "Please fill in all required fields (marked with *).")
            return
        }

        // Show loading indicator
        let loadingAlert = UIAlertController(title: "Posting...", message: "Please wait", preferredStyle: .alert)
        present(loadingAlert, animated: true)

        // Force refresh auth token to ensure Storage/Firestore can verify it
        user.getIDTokenForcingRefresh(true) { [weak self] token, error in
            guard let self = self else { return }
            
            if let error = error {
                DispatchQueue.main.async {
                    loadingAlert.dismiss(animated: true) {
                        self.showAlert(title: "Authentication Error", 
                                     message: "Failed to refresh auth token: \(error.localizedDescription)")
                    }
                }
                return
            }
            
            print("✅ Auth token refreshed successfully")
            
            // Upload images first if present
            self.uploadImages { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .success(let imageURLs):
                // Build a LostItem
                let df = DateFormatter()
                df.dateFormat = "yyyy-MM-dd"
                let todayString = df.string(from: Date())

                let newItem = LostItem(
                    title: title,
                    description: description,
                    location: location,
                    date: todayString,
                    contact: contact?.isEmpty == false ? contact : nil,
                    imageURLs: imageURLs.isEmpty ? nil : imageURLs,
                    documentID: nil
                )

                // Save to Firestore
                self.saveToFirestore(item: newItem, userID: user.uid) { firestoreResult in
                    DispatchQueue.main.async {
                        loadingAlert.dismiss(animated: true) {
                            switch firestoreResult {
                            case .success(let documentID):
                                // Create item with document ID
                                let finalItem = LostItem(
                                    title: title,
                                    description: description,
                                    location: location,
                                    date: todayString,
                                    contact: contact?.isEmpty == false ? contact : nil,
                                    imageURLs: imageURLs.isEmpty ? nil : imageURLs,
                                    documentID: documentID
                                )
                                
                                // Add to shared manager
                                LostItemsManager.shared.addItem(finalItem)
                                
                                // Tell delegate
                                self.delegate?.postItemViewController(self, didPostItem: finalItem)

                                self.showAlert(title: "Success", message: "Your lost item has been posted!") {
                                    // Clear the form
                                    self.titleTextField.text = ""
                                    self.descriptionTextView.text = ""
                                    self.locationTextField.text = ""
                                    self.selectedPlaceName = nil
                                    self.selectedLatitude = nil
                                    self.selectedLongitude = nil
                                    self.contactTextField.text = ""
                                    self.selectedImages = []
                                    self.updateImagesDisplay()
                                }
                                
                            case .failure(let error):
                                self.showAlert(title: "Error", 
                                             message: "Failed to save item: \(error.localizedDescription)\n\nPlease check your Firebase Firestore security rules.")
                            }
                        }
                    }
                }
                
            case .failure(let error):
                DispatchQueue.main.async {
                    loadingAlert.dismiss(animated: true) {
                        self.showAlert(title: "Upload Error", 
                                     message: "Failed to upload image: \(error.localizedDescription)\n\nPlease check your Firebase Storage security rules.")
                    }
                }
            }
            }
        }
    }
    
    private func uploadImages(completion: @escaping (Result<[String], Error>) -> Void) {
        guard !selectedImages.isEmpty else {
            completion(.success([]))
            return
        }
        
        var uploadedURLs: [String] = []
        let dispatchGroup = DispatchGroup()
        var uploadError: Error?
        
        for (index, image) in selectedImages.enumerated() {
            dispatchGroup.enter()
            
            // Resize image to reduce storage size
            guard let imageData = image.jpegData(compressionQuality: 0.7) else {
                dispatchGroup.leave()
                continue
            }
            
            let filename = "\(UUID().uuidString)_\(index).jpg"
            let storageRef = storage.reference().child("item_images").child(filename)
            
            // Add metadata with custom claims
            let metadata = StorageMetadata()
            metadata.contentType = "image/jpeg"
            if let userId = Auth.auth().currentUser?.uid {
                metadata.customMetadata = ["uploadedBy": userId]
            }
            
            print("📤 Uploading image \(index + 1)/\(selectedImages.count) to: \(storageRef.fullPath)")
            
            storageRef.putData(imageData, metadata: metadata) { metadata, error in
                if let error = error {
                    print("❌ Error uploading image \(index + 1): \(error.localizedDescription)")
                    uploadError = error
                    dispatchGroup.leave()
                    return
                }
                
                storageRef.downloadURL { url, error in
                    if let error = error {
                        print("❌ Error getting download URL for image \(index + 1): \(error.localizedDescription)")
                        uploadError = error
                    } else if let urlString = url?.absoluteString {
                        print("✅ Image \(index + 1) uploaded successfully")
                        uploadedURLs.append(urlString)
                    }
                    dispatchGroup.leave()
                }
            }
        }
        
        dispatchGroup.notify(queue: .main) {
            if let error = uploadError {
                completion(.failure(error))
            } else {
                completion(.success(uploadedURLs))
            }
        }
    }
    
    private func saveToFirestore(item: LostItem, userID: String, completion: @escaping (Result<String?, Error>) -> Void) {
        var data: [String: Any] = [
            "title": item.title,
            "description": item.description,
            "location": item.location,
            "date": item.date,
            "userID": userID,
            "timestamp": FieldValue.serverTimestamp(),
            "claimStatus": ClaimStatus.unclaimed.rawValue
        ]
        
        // Add poster email
        if let email = Auth.auth().currentUser?.email {
            data["posterEmail"] = email
        }
        
        // Add coordinates if available
        if let lat = selectedLatitude, let lon = selectedLongitude {
            data["latitude"] = lat
            data["longitude"] = lon
        }
        
        if let contact = item.contact {
            data["contact"] = contact
        }
        
        // Save multiple images
        if let imageURLs = item.imageURLs, !imageURLs.isEmpty {
            data["imageURLs"] = imageURLs
        }
        
        var docRef: DocumentReference?
        docRef = db.collection("lostItems").addDocument(data: data) { error in
            if let error = error {
                print("❌ Error saving to Firestore: \(error.localizedDescription)")
                completion(.failure(error))
            } else {
                print("✅ Document saved successfully with ID: \(docRef?.documentID ?? "unknown")")
                completion(.success(docRef?.documentID))
            }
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
    
    // MARK: - Image Picker
    
    @objc private func addImageTapped() {
        guard selectedImages.count < maxImages else { return }
        
        let alert = UIAlertController(title: "Add Photo", message: "Choose an option", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Camera", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .camera)
        })
        
        alert.addAction(UIAlertAction(title: "Photo Library", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .photoLibrary)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popover = alert.popoverPresentationController {
            popover.sourceView = addImageButton
            popover.sourceRect = addImageButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func presentImagePicker(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else {
            showAlert(title: "Error", message: "This source type is not available on this device.")
            return
        }
        
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = self
        picker.allowsEditing = true
        present(picker, animated: true)
    }
}

// MARK: - UIImagePickerControllerDelegate

extension PostItemViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        var pickedImage: UIImage?
        if let editedImage = info[.editedImage] as? UIImage {
            pickedImage = editedImage
        } else if let originalImage = info[.originalImage] as? UIImage {
            pickedImage = originalImage
        }
        
        if let image = pickedImage, selectedImages.count < maxImages {
            selectedImages.append(image)
            updateImagesDisplay()
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}

// MARK: - GMSAutocompleteViewControllerDelegate

extension PostItemViewController: GMSAutocompleteViewControllerDelegate {
    func viewController(_ viewController: GMSAutocompleteViewController, didAutocompleteWith place: GMSPlace) {
        // Use the place name or formatted address
        let locationName = place.name ?? place.formattedAddress ?? "Unknown Location"
        locationTextField.text = locationName
        selectedPlaceName = locationName
        
        // Store coordinates
        let coordinate = place.coordinate
        selectedLatitude = coordinate.latitude
        selectedLongitude = coordinate.longitude
        
        print("📍 Selected location: \(locationName)")
        print("📍 Coordinates: \(coordinate.latitude), \(coordinate.longitude)")
        
        dismiss(animated: true)
    }
    
    func viewController(_ viewController: GMSAutocompleteViewController, didFailAutocompleteWithError error: Error) {
        print("❌ Places Autocomplete error: \(error.localizedDescription)")
        dismiss(animated: true)
    }
    
    func wasCancelled(_ viewController: GMSAutocompleteViewController) {
        dismiss(animated: true)
    }
}

// MARK: - CLLocationManagerDelegate
extension PostItemViewController: CLLocationManagerDelegate {
    @objc private func useCurrentLocation() {
        guard locationTextField.isEnabled else { return }
        
        let status = locationManager.authorizationStatus
        
        switch status {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .restricted, .denied:
            showAlert(title: "Location Access Denied", 
                     message: "Please enable location access in Settings to use this feature.")
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        @unknown default:
            break
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.first else { return }
        
        selectedLatitude = location.coordinate.latitude
        selectedLongitude = location.coordinate.longitude
        
        // Reverse geocode to get a readable location name
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            guard let self = self else { return }
            
            if let error = error {
                print("❌ Reverse geocoding error: \(error.localizedDescription)")
                self.locationTextField.text = "Current Location (\(String(format: "%.4f", location.coordinate.latitude)), \(String(format: "%.4f", location.coordinate.longitude)))"
                self.selectedPlaceName = "Current Location"
                return
            }
            
            if let placemark = placemarks?.first {
                var locationParts: [String] = []
                
                if let name = placemark.name {
                    locationParts.append(name)
                }
                if let locality = placemark.locality {
                    locationParts.append(locality)
                }
                
                let locationName = locationParts.joined(separator: ", ")
                self.locationTextField.text = locationName.isEmpty ? "Current Location" : locationName
                self.selectedPlaceName = self.locationTextField.text
                
                print("📍 Current location: \(self.locationTextField.text ?? "")")
                print("📍 Coordinates: \(location.coordinate.latitude), \(location.coordinate.longitude)")
            }
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("❌ Location error: \(error.localizedDescription)")
        showAlert(title: "Location Error", message: "Unable to get your current location. Please try again.")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        }
    }
}
