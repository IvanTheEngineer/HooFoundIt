//
//  EditPostViewController.swift
//  HooFoundIt
//

import UIKit
import FirebaseAuth
import FirebaseStorage
import FirebaseFirestore
import Photos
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
    private let locationTextField = UITextField()
    private let contactTextField = UITextField()
    
    private let titleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let locationLabel = UILabel()
    private let contactLabel = UILabel()
    private let imageLabel = UILabel()
    
    private let saveButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    
    private let imageView = UIImageView()
    private let changeImageButton = UIButton(type: .system)
    private var selectedImage: UIImage?
    private var imageChanged = false
    
    private var selectedPlaceName: String?
    private var selectedLatitude: Double?
    private var selectedLongitude: Double?
    
    private let locationManager = CLLocationManager()
    private var currentLocationButton: UIButton!
    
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
        title = "Edit Post"
        
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        // Setup all text fields and labels (same as PostItemViewController)
        setupLabels()
        setupTextFields()
        setupButtons()
        setupImageView()
        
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
            
            // Title
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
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
            
            currentLocationButton.topAnchor.constraint(equalTo: locationTextField.bottomAnchor, constant: 8),
            currentLocationButton.leadingAnchor.constraint(equalTo: locationTextField.leadingAnchor),
            currentLocationButton.heightAnchor.constraint(equalToConstant: 30),
            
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
            
            changeImageButton.topAnchor.constraint(equalTo: imageLabel.bottomAnchor, constant: 10),
            changeImageButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            changeImageButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            changeImageButton.heightAnchor.constraint(equalToConstant: 50),
            
            imageView.topAnchor.constraint(equalTo: changeImageButton.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: changeImageButton.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: changeImageButton.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: changeImageButton.bottomAnchor),
            
            // Buttons
            saveButton.topAnchor.constraint(equalTo: changeImageButton.bottomAnchor, constant: 36),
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
        [titleLabel, descriptionLabel, locationLabel, contactLabel, imageLabel].forEach { label in
            label.font = .systemFont(ofSize: 15, weight: .semibold)
            label.textColor = .secondaryLabel
            label.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(label)
        }
        
        titleLabel.text = "Title *"
        descriptionLabel.text = "Description *"
        locationLabel.text = "Location Found *"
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
        
        // Location field
        setupLocationField()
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
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(openPlacesPicker))
        locationTextField.addGestureRecognizer(tapGesture)
        
        let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        searchIcon.tintColor = .systemOrange
        searchIcon.contentMode = .scaleAspectFit
        let iconContainer = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 30))
        searchIcon.frame = CGRect(x: 10, y: 5, width: 20, height: 20)
        iconContainer.addSubview(searchIcon)
        locationTextField.rightView = iconContainer
        locationTextField.rightViewMode = .always
        
        contentView.addSubview(locationTextField)
        
        // Current location button
        currentLocationButton = UIButton(type: .system)
        currentLocationButton.setTitle("📍 Use Current Location", for: .normal)
        currentLocationButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        currentLocationButton.setTitleColor(.systemBlue, for: .normal)
        currentLocationButton.addTarget(self, action: #selector(useCurrentLocation), for: .touchUpInside)
        currentLocationButton.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(currentLocationButton)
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
    
    private func setupImageView() {
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.backgroundColor = .secondarySystemBackground
        imageView.layer.cornerRadius = 12
        imageView.isHidden = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)
        
        changeImageButton.setTitle("Change Photo", for: .normal)
        changeImageButton.backgroundColor = .secondarySystemBackground
        changeImageButton.setTitleColor(.systemOrange, for: .normal)
        changeImageButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        changeImageButton.layer.borderColor = UIColor.systemOrange.cgColor
        changeImageButton.layer.borderWidth = 1.5
        changeImageButton.layer.cornerRadius = 12
        changeImageButton.translatesAutoresizingMaskIntoConstraints = false
        changeImageButton.addTarget(self, action: #selector(changeImageTapped), for: .touchUpInside)
        contentView.addSubview(changeImageButton)
    }
    
    private func populateFields() {
        titleTextField.text = item.title
        descriptionTextView.text = item.description
        locationTextField.text = item.location
        contactTextField.text = item.contact
        
        selectedPlaceName = item.location
        selectedLatitude = item.latitude
        selectedLongitude = item.longitude
        
        // Load existing image (first image from the array)
        if let imageURL = item.previewImageURL, let url = URL(string: imageURL) {
            URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        self?.imageView.image = image
                        self?.imageView.isHidden = false
                        self?.changeImageButton.isHidden = true
                    }
                }
            }.resume()
        }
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
              let location = locationTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !location.isEmpty,
              let docID = item.documentID else {
            showAlert(title: "Missing Info", message: "Please fill in all required fields (Title, Description, Location)")
            return
        }
        
        saveButton.isEnabled = false
        saveButton.setTitle("Saving...", for: .normal)
        
        // Prepare update data
        var updateData: [String: Any] = [
            "title": title,
            "description": description,
            "location": location
        ]
        
        if let contact = contactTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !contact.isEmpty {
            updateData["contact"] = contact
        }
        
        if let lat = selectedLatitude, let lon = selectedLongitude {
            updateData["latitude"] = lat
            updateData["longitude"] = lon
        }
        
        // Handle image upload if changed
        if imageChanged, let image = selectedImage {
            uploadImage(image) { [weak self] result in
                guard let self = self else { return }
                
                switch result {
                case .success(let imageURL):
                    updateData["imageURL"] = imageURL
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
                self.showAlert(title: "Success", message: "Post updated successfully!") {
                    self.dismiss(animated: true)
                }
            }
        }
    }
    
    private func uploadImage(_ image: UIImage, completion: @escaping (Result<String, Error>) -> Void) {
        guard let imageData = image.jpegData(compressionQuality: 0.6) else {
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to process image"])))
            return
        }
        
        let filename = UUID().uuidString + ".jpg"
        let storageRef = storage.reference().child("item_images/\(filename)")
        
        storageRef.putData(imageData, metadata: nil) { metadata, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            storageRef.downloadURL { url, error in
                if let error = error {
                    completion(.failure(error))
                } else if let url = url {
                    completion(.success(url.absoluteString))
                }
            }
        }
    }
    
    @objc private func cancelTapped() {
        dismiss(animated: true)
    }
    
    @objc private func changeImageTapped() {
        let alert = UIAlertController(title: "Change Photo", message: "Choose an option", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Take Photo", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .camera)
        })
        
        alert.addAction(UIAlertAction(title: "Choose from Library", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .photoLibrary)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    @objc private func openPlacesPicker() {
        let autocompleteController = GMSAutocompleteViewController()
        autocompleteController.delegate = self
        
        let fields: GMSPlaceField = [.name, .formattedAddress, .coordinate]
        autocompleteController.placeFields = fields
        
        present(autocompleteController, animated: true)
    }
    
    @objc private func useCurrentLocation() {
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
    
    private func presentImagePicker(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else { return }
        
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = self
        present(picker, animated: true)
    }
    
    private func showAlert(title: String, message: String, completion: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion?() })
        present(alert, animated: true)
    }
}

// MARK: - UIImagePickerControllerDelegate
extension EditPostViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        guard let image = info[.originalImage] as? UIImage else { return }
        
        selectedImage = image
        imageChanged = true
        imageView.image = image
        imageView.isHidden = false
        changeImageButton.isHidden = true
    }
}

// MARK: - GMSAutocompleteViewControllerDelegate
extension EditPostViewController: GMSAutocompleteViewControllerDelegate {
    func viewController(_ viewController: GMSAutocompleteViewController, didAutocompleteWith place: GMSPlace) {
        let locationName = place.name ?? place.formattedAddress ?? "Unknown Location"
        locationTextField.text = locationName
        selectedPlaceName = locationName
        
        let coordinate = place.coordinate
        selectedLatitude = coordinate.latitude
        selectedLongitude = coordinate.longitude
        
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
        
        selectedLatitude = location.coordinate.latitude
        selectedLongitude = location.coordinate.longitude
        
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            guard let self = self else { return }
            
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
