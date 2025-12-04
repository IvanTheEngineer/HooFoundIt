//
//  EditPostViewController.swift
//  HooFoundIt
//

import UIKit
import FirebaseAuth
import FirebaseStorage
import FirebaseFirestore
import Photos
import PhotosUI
import GooglePlaces
import CoreLocation

final class EditPostViewController: UIViewController {

    // MARK: - Properties
    private let item: LostItem
    private let db = Firestore.firestore()
    private let storage = Storage.storage()
    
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
    
    private let saveButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let aiAssistButton = UIButton(type: .system)
    
    private let infoLabel = UILabel()
    
    // Image picker - support multiple images
    private let imagesScrollView = UIScrollView()
    private let imagesStackView = UIStackView()
    private let addImageButton = UIButton(type: .system)
    private let reorderHintLabel = UILabel()
    private var selectedImages: [UIImage] = []
    private var existingImageURLs: [String] = []  // Track existing URLs from item
    private let maxImages = 5
    private var imagesScrollViewHeightConstraint: NSLayoutConstraint!
    private var imagesChanged = false
    
    // Google Places - for Stored At location
    private var selectedStoredAtPlaceName: String?
    private var selectedStoredAtLatitude: Double?
    private var selectedStoredAtLongitude: Double?
    
    // Google Places - for Found At location (optional)
    private var selectedFoundAtPlaceName: String?
    private var selectedFoundAtLatitude: Double?
    private var selectedFoundAtLongitude: Double?
    
    private let locationManager = CLLocationManager()
    private var currentStoredAtLocationButton: UIButton!
    private var currentFoundAtLocationButton: UIButton!
    
    // Track which location field is being edited
    private enum LocationFieldType {
        case storedAt
        case foundAt
    }
    private var currentLocationFieldType: LocationFieldType = .storedAt
    
    // MARK: - Init
    init(item: LostItem) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        populateFields()
        setupKeyboardObservers()
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(endEditing))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Setup
    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "Edit"
        
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .onDrag
        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        // Info label
        infoLabel.text = "Edit lost item"
        infoLabel.font = .systemFont(ofSize: 17, weight: .medium)
        infoLabel.textColor = .secondaryLabel
        infoLabel.textAlignment = .center
        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(infoLabel)
        
        // Setup all text fields and labels (same as PostItemViewController)
        setupLabels()
        setupTextFields()
        setupButtons()
        setupImagePickerUI()
        setupAIAssistButton()
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            // Info label
            infoLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            infoLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            infoLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            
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
            
            addImageButton.topAnchor.constraint(equalTo: imagesScrollView.bottomAnchor, constant: 10),
            addImageButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            addImageButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            addImageButton.heightAnchor.constraint(equalToConstant: 50),
            
            reorderHintLabel.topAnchor.constraint(equalTo: addImageButton.bottomAnchor, constant: 8),
            reorderHintLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            reorderHintLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            
            // Buttons
            saveButton.topAnchor.constraint(equalTo: reorderHintLabel.bottomAnchor, constant: 28),
            saveButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            saveButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            saveButton.heightAnchor.constraint(equalToConstant: 56),
            
            cancelButton.topAnchor.constraint(equalTo: saveButton.bottomAnchor, constant: 12),
            cancelButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            cancelButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            cancelButton.heightAnchor.constraint(equalToConstant: 44),
            cancelButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -40)
        ])
    }
    
    private func setupLabels() {
        [titleLabel, descriptionLabel, storedAtLocationLabel, foundAtLocationLabel, contactLabel, imageLabel].forEach { label in
            label.font = .systemFont(ofSize: 15, weight: .semibold)
            label.textColor = .secondaryLabel
            label.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(label)
        }
        
        titleLabel.text = "Title *"
        descriptionLabel.text = "Description *"
        storedAtLocationLabel.text = "Stored At Location *"
        foundAtLocationLabel.text = "Found At Location (Optional)"
        contactLabel.text = "Contact Info (optional)"
        imageLabel.text = "Photo (optional)"
    }
    
    private func setupTextFields() {
        [titleTextField, contactTextField].forEach { textField in
            setupTextField(textField)
        }
        
        titleTextField.placeholder = "e.g., UVA Student ID"
        titleTextField.autocapitalizationType = .words
        
        contactTextField.placeholder = "e.g., email@virginia.edu"
        contactTextField.keyboardType = .emailAddress
        contactTextField.autocapitalizationType = .none
        
        // Description text view
        descriptionTextView.font = .systemFont(ofSize: 17)
        descriptionTextView.backgroundColor = .secondarySystemBackground
        descriptionTextView.layer.borderColor = UIColor.systemGray4.cgColor
        descriptionTextView.layer.borderWidth = 1.5
        descriptionTextView.layer.cornerRadius = 12
        descriptionTextView.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8)
        descriptionTextView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(descriptionTextView)
        
        // Location fields
        setupStoredAtLocationField()
        setupFoundAtLocationField()
    }
    
    private func setupTextField(_ textField: UITextField) {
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
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(openStoredAtPlacesPicker))
        storedAtLocationTextField.addGestureRecognizer(tapGesture)
        
        let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        searchIcon.tintColor = .systemOrange
        searchIcon.contentMode = .scaleAspectFit
        let iconContainer = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 30))
        searchIcon.frame = CGRect(x: 10, y: 5, width: 20, height: 20)
        iconContainer.addSubview(searchIcon)
        storedAtLocationTextField.rightView = iconContainer
        storedAtLocationTextField.rightViewMode = .always
        
        contentView.addSubview(storedAtLocationTextField)
        
        // Current location button
        currentStoredAtLocationButton = UIButton(type: .system)
        currentStoredAtLocationButton.setTitle("📍 Use Current Location", for: .normal)
        currentStoredAtLocationButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        currentStoredAtLocationButton.setTitleColor(.systemBlue, for: .normal)
        currentStoredAtLocationButton.addTarget(self, action: #selector(useCurrentStoredAtLocation), for: .touchUpInside)
        currentStoredAtLocationButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(currentStoredAtLocationButton)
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
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(openFoundAtPlacesPicker))
        foundAtLocationTextField.addGestureRecognizer(tapGesture)
        
        // Add right view (search icon or clear button)
        updateFoundAtLocationRightView()
        
        contentView.addSubview(foundAtLocationTextField)
        
        // Current location button
        currentFoundAtLocationButton = UIButton(type: .system)
        currentFoundAtLocationButton.setTitle("📍 Use Current Location", for: .normal)
        currentFoundAtLocationButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        currentFoundAtLocationButton.setTitleColor(.systemBlue, for: .normal)
        currentFoundAtLocationButton.addTarget(self, action: #selector(useCurrentFoundAtLocation), for: .touchUpInside)
        currentFoundAtLocationButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(currentFoundAtLocationButton)
    }
    
    private func setupButtons() {
        saveButton.setTitle("Save Changes", for: .normal)
        saveButton.backgroundColor = .systemOrange
        saveButton.setTitleColor(.white, for: .normal)
        saveButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        saveButton.layer.cornerRadius = 14
        saveButton.translatesAutoresizingMaskIntoConstraints = false
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        contentView.addSubview(saveButton)
        
        cancelButton.setTitle("Cancel", for: .normal)
        cancelButton.setTitleColor(.systemRed, for: .normal)
        cancelButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        contentView.addSubview(cancelButton)
    }
    
    private func setupImagePickerUI() {
        // Configure scroll view for horizontal scrolling
        imagesScrollView.showsHorizontalScrollIndicator = true
        imagesScrollView.isHidden = true // Initially hidden
        imagesScrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imagesScrollView)
        
        // Configure stack view for images
        imagesStackView.axis = .horizontal
        imagesStackView.spacing = 10
        imagesStackView.alignment = .center
        imagesStackView.translatesAutoresizingMaskIntoConstraints = false
        imagesScrollView.addSubview(imagesStackView)
        
        NSLayoutConstraint.activate([
            imagesStackView.topAnchor.constraint(equalTo: imagesScrollView.topAnchor),
            imagesStackView.leadingAnchor.constraint(equalTo: imagesScrollView.leadingAnchor),
            imagesStackView.trailingAnchor.constraint(equalTo: imagesScrollView.trailingAnchor),
            imagesStackView.bottomAnchor.constraint(equalTo: imagesScrollView.bottomAnchor),
            imagesStackView.heightAnchor.constraint(equalTo: imagesScrollView.heightAnchor)
        ])
        
        // Create height constraint for animation
        imagesScrollViewHeightConstraint = imagesScrollView.heightAnchor.constraint(equalToConstant: 0)
        imagesScrollViewHeightConstraint.isActive = true
        
        // Configure add image button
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
    }
    
    private func populateFields() {
        titleTextField.text = item.title
        descriptionTextView.text = item.description
        storedAtLocationTextField.text = item.storedAtLocation
        foundAtLocationTextField.text = item.foundAtLocation
        contactTextField.text = item.contact
        updateFoundAtLocationRightView()
        
        selectedStoredAtPlaceName = item.storedAtLocation
        selectedStoredAtLatitude = item.storedAtLatitude
        selectedStoredAtLongitude = item.storedAtLongitude
        
        selectedFoundAtPlaceName = item.foundAtLocation
        selectedFoundAtLatitude = item.foundAtLatitude
        selectedFoundAtLongitude = item.foundAtLongitude
        
        // Load existing images from URLs
        if let imageURLs = item.imageURLs, !imageURLs.isEmpty {
            existingImageURLs = imageURLs
            let dispatchGroup = DispatchGroup()
            var loadedImages: [(index: Int, image: UIImage)] = []
            
            for (index, urlString) in imageURLs.enumerated() {
                guard let url = URL(string: urlString) else { continue }
                dispatchGroup.enter()
                
                URLSession.shared.dataTask(with: url) { data, _, _ in
                    defer { dispatchGroup.leave() }
                    if let data = data, let image = UIImage(data: data) {
                        loadedImages.append((index, image))
                    }
                }.resume()
            }
            
            dispatchGroup.notify(queue: .main) { [weak self] in
                // Sort by index to maintain order
                let sortedImages = loadedImages.sorted(by: { $0.index < $1.index }).map({ $0.image })
                self?.selectedImages = sortedImages
                self?.updateImagesDisplay()
            }
        }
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
            addImageButton.isEnabled = true
            addImageButton.alpha = 1.0
        }
        
        // Show reorder hint when there are 2+ images
        reorderHintLabel.isHidden = selectedImages.count < 2
        
        // Mark that images have been changed
        imagesChanged = true
    }
    
    @objc private func handleImageLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard let containerView = gesture.view else { return }
        let location = gesture.location(in: imagesStackView)
        
        switch gesture.state {
        case .began:
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
            
            UIView.animate(withDuration: 0.2) {
                containerView.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
                containerView.alpha = 0.8
                containerView.layer.shadowColor = UIColor.black.cgColor
                containerView.layer.shadowOpacity = 0.5
                containerView.layer.shadowRadius = 8
                containerView.layer.shadowOffset = CGSize(width: 0, height: 4)
            }
            
        case .changed:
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
                let imageToMove = selectedImages[currentIndex]
                selectedImages.remove(at: currentIndex)
                selectedImages.insert(imageToMove, at: targetIndex)
                
                // Animate the reorder without rebuilding views
                UIView.animate(withDuration: 0.3) {
                    self.imagesStackView.removeArrangedSubview(containerView)
                    self.imagesStackView.insertArrangedSubview(containerView, at: targetIndex)
                    containerView.tag = targetIndex
                    
                    for (index, view) in self.imagesStackView.arrangedSubviews.enumerated() {
                        view.tag = index
                    }
                    
                    self.imagesStackView.layoutIfNeeded()
                }
            }
            
        case .ended, .cancelled:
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
        // Also remove from existing URLs if within range
        if index < existingImageURLs.count {
            existingImageURLs.remove(at: index)
        }
        updateImagesDisplay()
    }
    
    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide), name: UIResponder.keyboardWillHideNotification, object: nil)
    }
    
    @objc private func keyboardWillShow(notification: NSNotification) {
        guard let userInfo = notification.userInfo,
              let keyboardFrame = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        scrollView.contentInset.bottom = keyboardFrame.height
        scrollView.verticalScrollIndicatorInsets.bottom = keyboardFrame.height
    }
    
    @objc private func keyboardWillHide(notification: NSNotification) {
        scrollView.contentInset.bottom = 0
        scrollView.verticalScrollIndicatorInsets.bottom = 0
    }
    
    @objc private func endEditing() {
        view.endEditing(true)
    }
    
    // MARK: - Actions
    @objc private func saveTapped() {
        guard let title = titleTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
              let description = descriptionTextView.text?.trimmingCharacters(in: .whitespacesAndNewlines), !description.isEmpty,
              let storedAtLocation = storedAtLocationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !storedAtLocation.isEmpty,
              let docID = item.documentID else {
            showAlert(title: "Missing Info", message: "Please fill in all required fields (Title, Description, Stored At Location)")
            return
        }
        
        let foundAtLocation = foundAtLocationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        
        saveButton.isEnabled = false
        saveButton.setTitle("Saving...", for: .normal)
        
        // Prepare update data
        var updateData: [String: Any] = [
            "title": title,
            "description": description,
            "storedAtLocation": storedAtLocation
        ]
        
        // Add optional found at location
        if let foundAt = foundAtLocation, !foundAt.isEmpty {
            updateData["foundAtLocation"] = foundAt
        }
        
        if let contact = contactTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !contact.isEmpty {
            updateData["contact"] = contact
        }
        
        // Add stored at coordinates if available
        if let lat = selectedStoredAtLatitude, let lon = selectedStoredAtLongitude {
            updateData["storedAtLatitude"] = lat
            updateData["storedAtLongitude"] = lon
        }
        
        // Add found at coordinates if available
        if let lat = selectedFoundAtLatitude, let lon = selectedFoundAtLongitude {
            updateData["foundAtLatitude"] = lat
            updateData["foundAtLongitude"] = lon
        }
        
        // Handle image upload if changed
        if imagesChanged {
            uploadImages { [weak self] result in
                guard let self = self else { return }
                
                switch result {
                case .success(let imageURLs):
                    if !imageURLs.isEmpty {
                        updateData["imageURLs"] = imageURLs
                    }
                    self.updateFirestore(docID: docID, data: updateData)
                case .failure(let error):
                    self.saveButton.isEnabled = true
                    self.saveButton.setTitle("Save Changes", for: .normal)
                    self.showAlert(title: "Upload Error", message: error.localizedDescription)
                }
            }
        } else {
            updateFirestore(docID: docID, data: updateData)
        }
    }
    
    private func updateFirestore(docID: String, data: [String: Any]) {
        db.collection("lostItems").document(docID).updateData(data) { [weak self] error in
            guard let self = self else { return }
            
            self.saveButton.isEnabled = true
            self.saveButton.setTitle("Save Changes", for: .normal)
            
            if let error = error {
                self.showAlert(title: "Error", message: "Failed to update: \(error.localizedDescription)")
            } else {
                // Notify that items have been updated
                NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
                
                self.showAlert(title: "Success", message: "Post updated successfully!") {
                    self.dismiss(animated: true)
                }
            }
        }
    }
    
    private func uploadImages(completion: @escaping (Result<[String], Error>) -> Void) {
        guard !selectedImages.isEmpty else {
            // If no new images, keep existing URLs
            completion(.success(existingImageURLs))
            return
        }
        
        var uploadedURLsByIndex: [Int: String] = [:]
        let dispatchGroup = DispatchGroup()
        var uploadError: Error?
        let syncQueue = DispatchQueue(label: "com.hoofoundit.imageUpload")
        
        for (index, image) in selectedImages.enumerated() {
            dispatchGroup.enter()
            
            guard let imageData = image.jpegData(compressionQuality: 0.7) else {
                dispatchGroup.leave()
                continue
            }
            
            let filename = "\(UUID().uuidString)_\(index).jpg"
            let storageRef = storage.reference().child("item_images").child(filename)
            
            storageRef.putData(imageData, metadata: nil) { metadata, error in
                if let error = error {
                    syncQueue.sync { uploadError = error }
                    dispatchGroup.leave()
                    return
                }
                
                storageRef.downloadURL { url, error in
                    if let error = error {
                        syncQueue.sync { uploadError = error }
                    } else if let urlString = url?.absoluteString {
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
                let orderedURLs = (0..<self.selectedImages.count).compactMap { uploadedURLsByIndex[$0] }
                completion(.success(orderedURLs))
            }
        }
    }
    
    @objc private func cancelTapped() {
        dismiss(animated: true)
    }
    
    @objc private func addImageTapped() {
        guard selectedImages.count < maxImages else { return }
        
        let alert = UIAlertController(title: "Add Photo", message: "Choose an option", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Take Photo", style: .default) { [weak self] _ in
            self?.presentCameraPicker()
        })
        
        alert.addAction(UIAlertAction(title: "Choose from Library", style: .default) { [weak self] _ in
            self?.presentPhotoPicker()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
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
    
    @objc private func openStoredAtPlacesPicker() {
        currentLocationFieldType = .storedAt
        let autocompleteController = GMSAutocompleteViewController()
        autocompleteController.delegate = self
        
        let fields: GMSPlaceField = [.name, .formattedAddress, .coordinate]
        autocompleteController.placeFields = fields
        
        present(autocompleteController, animated: true)
    }
    
    @objc private func openFoundAtPlacesPicker() {
        currentLocationFieldType = .foundAt
        let autocompleteController = GMSAutocompleteViewController()
        autocompleteController.delegate = self
        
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
    
    @objc private func useCurrentStoredAtLocation() {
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
    
    
    private func showAlert(title: String, message: String, completion: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion?() })
        present(alert, animated: true)
    }
    
    // MARK: - AI Assist
    
    @objc private func aiAssistTapped() {
        let alert = UIAlertController(title: "AI Autofill", message: "Upload a photo of your lost item, and AI will help fill in the details", preferredStyle: .actionSheet)
        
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
}

// MARK: - UIImagePickerControllerDelegate (Camera and AI Assist)
extension EditPostViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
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
}

// MARK: - PHPickerViewControllerDelegate (Photo Library - Multiple Selection)
extension EditPostViewController: PHPickerViewControllerDelegate {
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
extension EditPostViewController: GMSAutocompleteViewControllerDelegate {
    func viewController(_ viewController: GMSAutocompleteViewController, didAutocompleteWith place: GMSPlace) {
        let locationName = place.name ?? place.formattedAddress ?? "Unknown Location"
        let coordinate = place.coordinate
        
        // Store coordinates based on which field is being edited
        switch currentLocationFieldType {
        case .storedAt:
            storedAtLocationTextField.text = locationName
            selectedStoredAtPlaceName = locationName
            selectedStoredAtLatitude = coordinate.latitude
            selectedStoredAtLongitude = coordinate.longitude
            
        case .foundAt:
            foundAtLocationTextField.text = locationName
            selectedFoundAtPlaceName = locationName
            selectedFoundAtLatitude = coordinate.latitude
            selectedFoundAtLongitude = coordinate.longitude
            updateFoundAtLocationRightView()
        }
        
        dismiss(animated: true)
    }
    
    func viewController(_ viewController: GMSAutocompleteViewController, didFailAutocompleteWithError error: Error) {
        dismiss(animated: true)
    }
    
    func wasCancelled(_ viewController: GMSAutocompleteViewController) {
        dismiss(animated: true)
    }
}

// MARK: - CLLocationManagerDelegate
extension EditPostViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.first else { return }
        
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            guard let self = self else { return }
            
            let coord = location.coordinate
            var locationName = "Current Location"
            
            if let placemark = placemarks?.first {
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
                
            case .foundAt:
                self.foundAtLocationTextField.text = locationName
                self.selectedFoundAtPlaceName = locationName
                self.selectedFoundAtLatitude = coord.latitude
                self.selectedFoundAtLongitude = coord.longitude
                self.updateFoundAtLocationRightView()
            }
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        showAlert(title: "Location Error", message: "Unable to get your current location. Please try again.")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        }
    }
}
