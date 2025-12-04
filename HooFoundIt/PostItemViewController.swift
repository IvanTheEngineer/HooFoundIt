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
import PhotosUI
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
    private let storedAtLocationTextField = UITextField()
    private let foundAtLocationTextField = UITextField()
    private let contactTextField = UITextField()

    private let titleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let storedAtLocationLabel = UILabel()
    private let foundAtLocationLabel = UILabel()
    private let contactLabel = UILabel()
    private let imageLabel = UILabel()

    private let submitButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let aiAssistButton = UIButton(type: .system)
    
    private let infoLabel = UILabel()
    private let loginPromptLabel = UILabel()
    
    // Image picker - support multiple images
    private let imagesScrollView = UIScrollView()
    private let imagesStackView = UIStackView()
    private let addImageButton = UIButton(type: .system)
    private let reorderHintLabel = UILabel()
    private var selectedImages: [UIImage] = []
    private let maxImages = 5
    private var imagesScrollViewHeightConstraint: NSLayoutConstraint!
    
    private var authListener: AuthStateDidChangeListenerHandle?
    private let storage = Storage.storage()
    private let db = Firestore.firestore()
    
    // Google Places - for Stored At location
    private var selectedStoredAtPlaceName: String?
    private var selectedStoredAtLatitude: Double?
    private var selectedStoredAtLongitude: Double?
    
    // Google Places - for Found At location (optional)
    private var selectedFoundAtPlaceName: String?
    private var selectedFoundAtLatitude: Double?
    private var selectedFoundAtLongitude: Double?
    
    // Location Manager
    private let locationManager = CLLocationManager()
    private var currentStoredAtLocationButton: UIButton!
    private var currentFoundAtLocationButton: UIButton!
    
    // Track which location field is being edited
    private enum LocationFieldType {
        case storedAt
        case foundAt
    }
    private var currentLocationFieldType: LocationFieldType = .storedAt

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
        storedAtLocationTextField.isEnabled = isLoggedIn
        foundAtLocationTextField.isEnabled = isLoggedIn
        contactTextField.isEnabled = isLoggedIn
        
        // Enable/disable submit button
        submitButton.isEnabled = isLoggedIn
        submitButton.alpha = isLoggedIn ? 1.0 : 0.5
        
        // Enable/disable image upload and AI autofill for unauthenticated users
        addImageButton.isEnabled = isLoggedIn
        addImageButton.alpha = isLoggedIn ? 1.0 : 0.5
        aiAssistButton.isEnabled = isLoggedIn
        aiAssistButton.alpha = isLoggedIn ? 1.0 : 0.5
        
        // Show/hide login prompt
        loginPromptLabel.isHidden = isLoggedIn
        infoLabel.isHidden = !isLoggedIn
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = .systemBackground

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .onDrag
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

        storedAtLocationLabel.text = "Stored At Location *"
        storedAtLocationLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        storedAtLocationLabel.textColor = .label

        foundAtLocationLabel.text = "Found At Location (Optional)"
        foundAtLocationLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        foundAtLocationLabel.textColor = .label

        contactLabel.text = "Contact Info"
        contactLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        contactLabel.textColor = .label

        imageLabel.text = "Add Image (Optional)"
        imageLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        imageLabel.textColor = .label

        [titleLabel, descriptionLabel, storedAtLocationLabel, foundAtLocationLabel, contactLabel, imageLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }

        // Fields with modern styling
        setupTextField(titleTextField, placeholder: "e.g., iPhone 15 Pro")
        setupStoredAtLocationField() // Special setup for stored at location with Places Autocomplete
        setupFoundAtLocationField() // Special setup for found at location with Places Autocomplete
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
        
        // AI Assist button
        setupAIAssistButton()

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
            
            // AI Assist Button (centered, compact)
            aiAssistButton.topAnchor.constraint(equalTo: infoLabel.bottomAnchor, constant: 12),
            aiAssistButton.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            aiAssistButton.heightAnchor.constraint(equalToConstant: 36),
            aiAssistButton.widthAnchor.constraint(equalToConstant: 120),
            
            // Title
            titleLabel.topAnchor.constraint(equalTo: aiAssistButton.bottomAnchor, constant: 24),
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

            // Stored At Location
            storedAtLocationLabel.topAnchor.constraint(equalTo: descriptionTextView.bottomAnchor, constant: 24),
            storedAtLocationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            storedAtLocationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            storedAtLocationTextField.topAnchor.constraint(equalTo: storedAtLocationLabel.bottomAnchor, constant: 10),
            storedAtLocationTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            storedAtLocationTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            storedAtLocationTextField.heightAnchor.constraint(equalToConstant: 50),

            currentStoredAtLocationButton.topAnchor.constraint(equalTo: storedAtLocationTextField.bottomAnchor, constant: 8),
            currentStoredAtLocationButton.leadingAnchor.constraint(equalTo: storedAtLocationTextField.leadingAnchor),
            currentStoredAtLocationButton.heightAnchor.constraint(equalToConstant: 30),

            // Found At Location (Optional)
            foundAtLocationLabel.topAnchor.constraint(equalTo: currentStoredAtLocationButton.bottomAnchor, constant: 20),
            foundAtLocationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            foundAtLocationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            foundAtLocationTextField.topAnchor.constraint(equalTo: foundAtLocationLabel.bottomAnchor, constant: 10),
            foundAtLocationTextField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            foundAtLocationTextField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            foundAtLocationTextField.heightAnchor.constraint(equalToConstant: 50),

            currentFoundAtLocationButton.topAnchor.constraint(equalTo: foundAtLocationTextField.bottomAnchor, constant: 8),
            currentFoundAtLocationButton.leadingAnchor.constraint(equalTo: foundAtLocationTextField.leadingAnchor),
            currentFoundAtLocationButton.heightAnchor.constraint(equalToConstant: 30),

            // Contact
            contactLabel.topAnchor.constraint(equalTo: currentFoundAtLocationButton.bottomAnchor, constant: 20),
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
            
            reorderHintLabel.topAnchor.constraint(equalTo: addImageButton.bottomAnchor, constant: 8),
            reorderHintLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            reorderHintLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            // Buttons
            submitButton.topAnchor.constraint(equalTo: reorderHintLabel.bottomAnchor, constant: 28),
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
    
    private func setupStoredAtLocationField() {
        storedAtLocationTextField.placeholder = "Tap to search location"
        storedAtLocationTextField.font = .systemFont(ofSize: 17)
        storedAtLocationTextField.backgroundColor = .secondarySystemBackground
        storedAtLocationTextField.borderStyle = .none
        storedAtLocationTextField.layer.borderColor = UIColor.systemGray4.cgColor
        storedAtLocationTextField.layer.borderWidth = 1.5
        storedAtLocationTextField.layer.cornerRadius = 12
        storedAtLocationTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        storedAtLocationTextField.leftViewMode = .always
        storedAtLocationTextField.translatesAutoresizingMaskIntoConstraints = false
        
        // Make it read-only and tappable
        storedAtLocationTextField.isUserInteractionEnabled = true
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(openStoredAtPlacesPicker))
        storedAtLocationTextField.addGestureRecognizer(tapGesture)
        
        // Add a search icon on the right
        let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        searchIcon.tintColor = .systemOrange
        searchIcon.contentMode = .scaleAspectFit
        let iconContainer = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 30))
        searchIcon.frame = CGRect(x: 10, y: 5, width: 20, height: 20)
        iconContainer.addSubview(searchIcon)
        storedAtLocationTextField.rightView = iconContainer
        storedAtLocationTextField.rightViewMode = .always
        
        contentView.addSubview(storedAtLocationTextField)
        
        // Add "Use Current Location" button
        currentStoredAtLocationButton = UIButton(type: .system)
        currentStoredAtLocationButton.setTitle("📍 Use Current Location", for: .normal)
        currentStoredAtLocationButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        currentStoredAtLocationButton.setTitleColor(.systemBlue, for: .normal)
        currentStoredAtLocationButton.addTarget(self, action: #selector(useCurrentStoredAtLocation), for: .touchUpInside)
        currentStoredAtLocationButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(currentStoredAtLocationButton)
        
        // Setup location manager
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    private func setupFoundAtLocationField() {
        foundAtLocationTextField.placeholder = "Tap to search location (optional)"
        foundAtLocationTextField.font = .systemFont(ofSize: 17)
        foundAtLocationTextField.backgroundColor = .secondarySystemBackground
        foundAtLocationTextField.borderStyle = .none
        foundAtLocationTextField.layer.borderColor = UIColor.systemGray4.cgColor
        foundAtLocationTextField.layer.borderWidth = 1.5
        foundAtLocationTextField.layer.cornerRadius = 12
        foundAtLocationTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        foundAtLocationTextField.leftViewMode = .always
        foundAtLocationTextField.translatesAutoresizingMaskIntoConstraints = false
        
        // Make it read-only and tappable
        foundAtLocationTextField.isUserInteractionEnabled = true
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(openFoundAtPlacesPicker))
        foundAtLocationTextField.addGestureRecognizer(tapGesture)
        
        // Add a search icon on the right (will be replaced with clear button when has content)
        updateFoundAtLocationRightView()
        
        contentView.addSubview(foundAtLocationTextField)
        
        // Add "Use Current Location" button
        currentFoundAtLocationButton = UIButton(type: .system)
        currentFoundAtLocationButton.setTitle("📍 Use Current Location", for: .normal)
        currentFoundAtLocationButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        currentFoundAtLocationButton.setTitleColor(.systemBlue, for: .normal)
        currentFoundAtLocationButton.addTarget(self, action: #selector(useCurrentFoundAtLocation), for: .touchUpInside)
        currentFoundAtLocationButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(currentFoundAtLocationButton)
    }
    
    @objc private func openStoredAtPlacesPicker() {
        guard storedAtLocationTextField.isEnabled else { return }
        
        currentLocationFieldType = .storedAt
        let autocompleteController = GMSAutocompleteViewController()
        autocompleteController.delegate = self
        
        // Customize appearance
        let fields: GMSPlaceField = [.name, .formattedAddress, .coordinate]
        autocompleteController.placeFields = fields
        
        present(autocompleteController, animated: true)
    }
    
    @objc private func openFoundAtPlacesPicker() {
        guard foundAtLocationTextField.isEnabled else { return }
        
        currentLocationFieldType = .foundAt
        let autocompleteController = GMSAutocompleteViewController()
        autocompleteController.delegate = self
        
        // Customize appearance
        let fields: GMSPlaceField = [.name, .formattedAddress, .coordinate]
        autocompleteController.placeFields = fields
        
        present(autocompleteController, animated: true)
    }
    
    private func updateFoundAtLocationRightView() {
        let hasContent = !(foundAtLocationTextField.text?.isEmpty ?? true)
        
        if hasContent {
            // Show clear button
            let clearButton = UIButton(type: .system)
            clearButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
            clearButton.tintColor = .systemGray
            clearButton.frame = CGRect(x: 0, y: 0, width: 40, height: 30)
            clearButton.addTarget(self, action: #selector(clearFoundAtLocation), for: .touchUpInside)
            foundAtLocationTextField.rightView = clearButton
        } else {
            // Show search icon
            let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
            searchIcon.tintColor = .systemOrange
            searchIcon.contentMode = .scaleAspectFit
            let iconContainer = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 30))
            searchIcon.frame = CGRect(x: 10, y: 5, width: 20, height: 20)
            iconContainer.addSubview(searchIcon)
            foundAtLocationTextField.rightView = iconContainer
        }
        foundAtLocationTextField.rightViewMode = .always
    }
    
    @objc private func clearFoundAtLocation() {
        foundAtLocationTextField.text = ""
        selectedFoundAtPlaceName = nil
        selectedFoundAtLatitude = nil
        selectedFoundAtLongitude = nil
        updateFoundAtLocationRightView()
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
        
        // Reorder hint label
        reorderHintLabel.text = "💡 Hold and drag to reorder"
        reorderHintLabel.font = .systemFont(ofSize: 12)
        reorderHintLabel.textColor = .secondaryLabel
        reorderHintLabel.textAlignment = .center
        reorderHintLabel.isHidden = true
        reorderHintLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(reorderHintLabel)
        
        // Constraints for image picker UI will be added to the main NSLayoutConstraint.activate call
    }
    
    private func setupAIAssistButton() {
        aiAssistButton.setTitle("AI Autofill", for: .normal)
        aiAssistButton.setTitleColor(.systemPurple, for: .normal)
        aiAssistButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        aiAssistButton.backgroundColor = .secondarySystemBackground
        aiAssistButton.layer.borderColor = UIColor.systemPurple.cgColor
        aiAssistButton.layer.borderWidth = 1.5
        aiAssistButton.layer.cornerRadius = 8
        aiAssistButton.addTarget(self, action: #selector(aiAssistTapped), for: .touchUpInside)
        aiAssistButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(aiAssistButton)
    }
    
    private func updateImagesDisplay() {
        // Clear existing thumbnails
        imagesStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        // Add thumbnails for each selected image
        for (index, image) in selectedImages.enumerated() {
            let container = UIView()
            container.translatesAutoresizingMaskIntoConstraints = false
            container.tag = index
            
            let imageView = UIImageView(image: image)
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.layer.cornerRadius = 8
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.isUserInteractionEnabled = true
            container.addSubview(imageView)
            
            // Add long press gesture for drag-to-reorder
            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleImageLongPress(_:)))
            longPress.minimumPressDuration = 0.3
            container.addGestureRecognizer(longPress)
            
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
        
        // Animate height change (extra 16px for remove button overflow)
        UIView.animate(withDuration: 0.3) {
            self.imagesScrollViewHeightConstraint.constant = hasImages ? 116 : 0
            self.view.layoutIfNeeded()
        }
        
        // Update button text
        if selectedImages.count >= maxImages {
            addImageButton.setTitle("📷 Max \(maxImages) Photos", for: .normal)
            addImageButton.isEnabled = false
            addImageButton.alpha = 0.5
        } else {
            addImageButton.setTitle("📷 Add Photo (\(selectedImages.count)/\(maxImages))", for: .normal)
            addImageButton.isEnabled = Auth.auth().currentUser != nil
            addImageButton.alpha = Auth.auth().currentUser != nil ? 1.0 : 0.5
        }
        
        // Show reorder hint when there are 2+ images
        reorderHintLabel.isHidden = selectedImages.count < 2
    }
    
    @objc private func handleImageLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard let containerView = gesture.view else { return }
        let location = gesture.location(in: imagesStackView)
        
        switch gesture.state {
        case .began:
            // Provide haptic feedback
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
            
            // Scale up and add shadow
            UIView.animate(withDuration: 0.2) {
                containerView.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
                containerView.alpha = 0.8
                containerView.layer.shadowColor = UIColor.black.cgColor
                containerView.layer.shadowOpacity = 0.5
                containerView.layer.shadowRadius = 8
                containerView.layer.shadowOffset = CGSize(width: 0, height: 4)
            }
            
        case .changed:
            // Find which index this location corresponds to
            var targetIndex: Int?
            for (index, view) in imagesStackView.arrangedSubviews.enumerated() {
                let frame = view.frame
                if location.x < frame.midX && index == 0 {
                    targetIndex = 0
                    break
                } else if location.x > frame.midX && location.x < frame.maxX + (imagesStackView.spacing / 2) {
                    targetIndex = index
                    break
                } else if location.x > frame.maxX && index == imagesStackView.arrangedSubviews.count - 1 {
                    targetIndex = index
                    break
                }
            }
            
            if let targetIndex = targetIndex, targetIndex != containerView.tag {
                let currentIndex = containerView.tag
                
                // Swap images in the array
                let imageToMove = selectedImages[currentIndex]
                selectedImages.remove(at: currentIndex)
                selectedImages.insert(imageToMove, at: targetIndex)
                
                // Animate the reorder without rebuilding views
                UIView.animate(withDuration: 0.3) {
                    self.imagesStackView.removeArrangedSubview(containerView)
                    self.imagesStackView.insertArrangedSubview(containerView, at: targetIndex)
                    containerView.tag = targetIndex
                    
                    // Update tags for all views
                    for (index, view) in self.imagesStackView.arrangedSubviews.enumerated() {
                        view.tag = index
                    }
                    
                    self.imagesStackView.layoutIfNeeded()
                }
            }
            
        case .ended, .cancelled:
            // Reset appearance
            UIView.animate(withDuration: 0.2) {
                containerView.transform = .identity
                containerView.alpha = 1.0
                containerView.layer.shadowOpacity = 0
            }
            
            // Update the display to refresh preview badges
            updateImagesDisplay()
            
        default:
            break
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
                print("Auth token exists (length: \(token.count))")
            } else if let error = error {
                print("Auth token error: \(error.localizedDescription)")
            }
        }
        
        // Validate required fields
        let title = titleTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let description = descriptionTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let storedAtLocation = storedAtLocationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let foundAtLocation = foundAtLocationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let contact = contactTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !title.isEmpty, !description.isEmpty, !storedAtLocation.isEmpty else {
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
            
            print("Auth token refreshed successfully")
            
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
                    storedAtLocation: storedAtLocation,
                    foundAtLocation: foundAtLocation?.isEmpty == false ? foundAtLocation : nil,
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
                                    storedAtLocation: storedAtLocation,
                                    foundAtLocation: foundAtLocation?.isEmpty == false ? foundAtLocation : nil,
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
                                    self.storedAtLocationTextField.text = ""
                                    self.foundAtLocationTextField.text = ""
                                    self.selectedStoredAtPlaceName = nil
                                    self.selectedStoredAtLatitude = nil
                                    self.selectedStoredAtLongitude = nil
                                    self.selectedFoundAtPlaceName = nil
                                    self.selectedFoundAtLatitude = nil
                                    self.selectedFoundAtLongitude = nil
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
        
        // Use dictionary to maintain order by index
        var uploadedURLsByIndex: [Int: String] = [:]
        let dispatchGroup = DispatchGroup()
        var uploadError: Error?
        let syncQueue = DispatchQueue(label: "com.hoofoundit.imageUpload")
        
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
            
            print("Uploading image \(index + 1)/\(selectedImages.count) to: \(storageRef.fullPath)")
            
            storageRef.putData(imageData, metadata: metadata) { metadata, error in
                if let error = error {
                    print("Error uploading image \(index + 1): \(error.localizedDescription)")
                    syncQueue.sync { uploadError = error }
                    dispatchGroup.leave()
                    return
                }
                
                storageRef.downloadURL { url, error in
                    if let error = error {
                        print("Error getting download URL for image \(index + 1): \(error.localizedDescription)")
                        syncQueue.sync { uploadError = error }
                    } else if let urlString = url?.absoluteString {
                        print("Image \(index + 1) uploaded successfully")
                        // Store URL with its index to maintain order
                        syncQueue.sync { uploadedURLsByIndex[index] = urlString }
                    }
                    dispatchGroup.leave()
                }
            }
        }
        
        dispatchGroup.notify(queue: .main) {
            if let error = uploadError {
                completion(.failure(error))
            } else {
                // Reconstruct array in the correct order
                let orderedURLs = (0..<self.selectedImages.count).compactMap { uploadedURLsByIndex[$0] }
                print("Uploaded \(orderedURLs.count) images in correct order")
                completion(.success(orderedURLs))
            }
        }
    }
    
    private func saveToFirestore(item: LostItem, userID: String, completion: @escaping (Result<String?, Error>) -> Void) {
        var data: [String: Any] = [
            "title": item.title,
            "description": item.description,
            "storedAtLocation": item.storedAtLocation,
            "date": item.date,
            "userID": userID,
            "timestamp": FieldValue.serverTimestamp(),
            "claimStatus": ClaimStatus.unclaimed.rawValue
        ]
        
        // Add optional found at location
        if let foundAt = item.foundAtLocation {
            data["foundAtLocation"] = foundAt
        }
        
        // Add poster email
        if let email = Auth.auth().currentUser?.email {
            data["posterEmail"] = email
        }
        
        // Add stored at coordinates if available
        if let lat = selectedStoredAtLatitude, let lon = selectedStoredAtLongitude {
            data["storedAtLatitude"] = lat
            data["storedAtLongitude"] = lon
        }
        
        // Add found at coordinates if available
        if let lat = selectedFoundAtLatitude, let lon = selectedFoundAtLongitude {
            data["foundAtLatitude"] = lat
            data["foundAtLongitude"] = lon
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
                print("Error saving to Firestore: \(error.localizedDescription)")
                completion(.failure(error))
            } else {
                print("Document saved successfully with ID: \(docRef?.documentID ?? "unknown")")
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
    
    @objc private func aiAssistTapped() {
        let alert = UIAlertController(title: "AI Assist", message: "Upload a photo of your lost item, and AI will help fill in the details", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Take Photo", style: .default) { [weak self] _ in
            self?.presentImagePickerForAI(sourceType: .camera)
        })
        
        alert.addAction(UIAlertAction(title: "Choose from Library", style: .default) { [weak self] _ in
            self?.presentImagePickerForAI(sourceType: .photoLibrary)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = aiAssistButton
            popover.sourceRect = aiAssistButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func presentImagePickerForAI(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else {
            return
        }
        
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = self
        picker.allowsEditing = false
        picker.view.tag = 999 // Tag to identify AI assist flow
        present(picker, animated: true)
    }
    
    private func analyzeImageWithAI(_ image: UIImage) {
        // Show loading
        let loadingAlert = UIAlertController(title: "Analyzing Image", message: "AI is analyzing your photo...", preferredStyle: .alert)
        present(loadingAlert, animated: true)
        
        AIAssistService.shared.analyzeImage(image) { [weak self] result in
            loadingAlert.dismiss(animated: true) {
                switch result {
                case .success(let details):
                    self?.autofillFormWithAIDetails(details, image: image)
                    self?.showAlert(title: "AI Analysis Complete", message: "Form has been auto-filled! Please review and adjust as needed.")
                    
                case .failure(let error):
                    self?.showAlert(title: "AI Error", message: error.localizedDescription)
                }
            }
        }
    }
    
    private func autofillFormWithAIDetails(_ details: ItemDetails, image: UIImage) {
        // Fill in the title
        titleTextField.text = details.title
        
        // Fill in the description
        descriptionTextView.text = details.description
        descriptionTextView.textColor = .label
        
        // Add the image to selected images (as first image for preview)
        if selectedImages.isEmpty {
            selectedImages.append(image)
        } else {
            selectedImages.insert(image, at: 0)
        }
        updateImagesDisplay()
        
        // Scroll to top to show the filled form
        scrollView.setContentOffset(.zero, animated: true)
    }
    
    @objc private func addImageTapped() {
        guard selectedImages.count < maxImages else { return }
        
        let alert = UIAlertController(title: "Add Photo", message: "Choose an option", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Camera", style: .default) { [weak self] _ in
            self?.presentCameraPicker()
        })
        
        alert.addAction(UIAlertAction(title: "Photo Library", style: .default) { [weak self] _ in
            self?.presentPhotoPicker()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popover = alert.popoverPresentationController {
            popover.sourceView = addImageButton
            popover.sourceRect = addImageButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func presentCameraPicker() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            showAlert(title: "Error", message: "Camera is not available on this device.")
            return
        }
        
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        picker.allowsEditing = true
        present(picker, animated: true)
    }
    
    private func presentPhotoPicker() {
        let remainingSlots = maxImages - selectedImages.count
        guard remainingSlots > 0 else { return }
        
        var config = PHPickerConfiguration()
        config.selectionLimit = remainingSlots
        config.filter = .images
        
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }
}

// MARK: - UIImagePickerControllerDelegate (Camera and AI Assist)

extension PostItemViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        var pickedImage: UIImage?
        if let editedImage = info[.editedImage] as? UIImage {
            pickedImage = editedImage
        } else if let originalImage = info[.originalImage] as? UIImage {
            pickedImage = originalImage
        }
        
        let isAIAssistFlow = (picker.view.tag == 999)
        
        picker.dismiss(animated: true) {
            guard let image = pickedImage else { return }
            
            if isAIAssistFlow {
                // AI Assist flow - analyze the image
                self.analyzeImageWithAI(image)
            } else {
                // Camera flow - just add the single image
                if self.selectedImages.count < self.maxImages {
                    self.selectedImages.append(image)
                    self.updateImagesDisplay()
                }
            }
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}

// MARK: - PHPickerViewControllerDelegate (Photo Library - Multiple Selection)

extension PostItemViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard !results.isEmpty else { return }
        
        let remainingSlots = maxImages - selectedImages.count
        let itemsToProcess = Array(results.prefix(remainingSlots))
        
        let group = DispatchGroup()
        var loadedImages: [(index: Int, image: UIImage)] = []
        let syncQueue = DispatchQueue(label: "com.hoofoundit.imagePicker")
        
        for (index, result) in itemsToProcess.enumerated() {
            group.enter()
            result.itemProvider.loadObject(ofClass: UIImage.self) { object, error in
                defer { group.leave() }
                if let image = object as? UIImage {
                    syncQueue.sync {
                        loadedImages.append((index, image))
                    }
                }
            }
        }
        
        group.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            // Sort by index to maintain selection order
            let sortedImages = loadedImages.sorted(by: { $0.index < $1.index }).map { $0.image }
            self.selectedImages.append(contentsOf: sortedImages)
            self.updateImagesDisplay()
        }
    }
}

// MARK: - GMSAutocompleteViewControllerDelegate

extension PostItemViewController: GMSAutocompleteViewControllerDelegate {
    func viewController(_ viewController: GMSAutocompleteViewController, didAutocompleteWith place: GMSPlace) {
        // Use the place name or formatted address
        let locationName = place.name ?? place.formattedAddress ?? "Unknown Location"
        let coordinate = place.coordinate
        
        // Store coordinates based on which field is being edited
        switch currentLocationFieldType {
        case .storedAt:
            storedAtLocationTextField.text = locationName
            selectedStoredAtPlaceName = locationName
            selectedStoredAtLatitude = coordinate.latitude
            selectedStoredAtLongitude = coordinate.longitude
            print("Selected stored at location: \(locationName)")
            
        case .foundAt:
            foundAtLocationTextField.text = locationName
            selectedFoundAtPlaceName = locationName
            selectedFoundAtLatitude = coordinate.latitude
            selectedFoundAtLongitude = coordinate.longitude
            updateFoundAtLocationRightView()
            print("Selected found at location: \(locationName)")
        }
        
        print("Coordinates: \(coordinate.latitude), \(coordinate.longitude)")
        
        dismiss(animated: true)
    }
    
    func viewController(_ viewController: GMSAutocompleteViewController, didFailAutocompleteWithError error: Error) {
        print("Places Autocomplete error: \(error.localizedDescription)")
        dismiss(animated: true)
    }
    
    func wasCancelled(_ viewController: GMSAutocompleteViewController) {
        dismiss(animated: true)
    }
}

// MARK: - CLLocationManagerDelegate
extension PostItemViewController: CLLocationManagerDelegate {
    @objc private func useCurrentStoredAtLocation() {
        guard storedAtLocationTextField.isEnabled else { return }
        
        currentLocationFieldType = .storedAt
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
    
    @objc private func useCurrentFoundAtLocation() {
        guard foundAtLocationTextField.isEnabled else { return }
        
        currentLocationFieldType = .foundAt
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
        
        // Reverse geocode to get a readable location name
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            guard let self = self else { return }
            
            let coord = location.coordinate
            var locationName = "Current Location"
            
            if let error = error {
                print("Reverse geocoding error: \(error.localizedDescription)")
                locationName = "Current Location (\(String(format: "%.4f", coord.latitude)), \(String(format: "%.4f", coord.longitude)))"
            } else if let placemark = placemarks?.first {
                var locationParts: [String] = []
                
                if let name = placemark.name {
                    locationParts.append(name)
                }
                if let locality = placemark.locality {
                    locationParts.append(locality)
                }
                
                locationName = locationParts.joined(separator: ", ")
                if locationName.isEmpty {
                    locationName = "Current Location"
                }
            }
            
            // Update the appropriate field based on current type
            switch self.currentLocationFieldType {
            case .storedAt:
                self.storedAtLocationTextField.text = locationName
                self.selectedStoredAtPlaceName = locationName
                self.selectedStoredAtLatitude = coord.latitude
                self.selectedStoredAtLongitude = coord.longitude
                print("Current stored at location: \(locationName)")
                
            case .foundAt:
                self.foundAtLocationTextField.text = locationName
                self.selectedFoundAtPlaceName = locationName
                self.selectedFoundAtLatitude = coord.latitude
                self.selectedFoundAtLongitude = coord.longitude
                self.updateFoundAtLocationRightView()
                print("Current found at location: \(locationName)")
            }
            
            print("Coordinates: \(coord.latitude), \(coord.longitude)")
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
        showAlert(title: "Location Error", message: "Unable to get your current location. Please try again.")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        }
    }
}
