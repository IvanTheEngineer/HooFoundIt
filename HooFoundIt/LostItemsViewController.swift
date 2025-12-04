//
//  LostItemsViewController.swift
//  HooFoundIt
//
//  Shows a Google Map with pins for lost items.
//  Uses dummy items + allows posting a new item from this screen.
//  Later you can swap dummy data for Firestore.
//

import UIKit
import GoogleMaps
import CoreLocation
import FirebaseAuth
import FirebaseFirestore

final class MapViewController: UIViewController {

    // MARK: - Map & helpers
    private var mapView: GMSMapView!
    private let geocoder = CLGeocoder()
    private var geocodeCache: [String: CLLocationCoordinate2D] = [:]
    
    // Store item reference for each marker
    private var markerItemMap: [GMSMarker: LostItem] = [:]
    
    // Common UVA locations to avoid geocoding failures
    private let commonLocations: [String: CLLocationCoordinate2D] = [
        "alderman library": CLLocationCoordinate2D(latitude: 38.0362, longitude: -78.5045),
        "clemons library": CLLocationCoordinate2D(latitude: 38.0365, longitude: -78.5078),
        "mem gym": CLLocationCoordinate2D(latitude: 38.0332, longitude: -78.5108),
        "memorial gym": CLLocationCoordinate2D(latitude: 38.0332, longitude: -78.5108),
        "newcomb hall": CLLocationCoordinate2D(latitude: 38.0357, longitude: -78.5034),
        "rice hall": CLLocationCoordinate2D(latitude: 38.0314, longitude: -78.5107),
        "clark hall": CLLocationCoordinate2D(latitude: 38.0334, longitude: -78.5089),
        "chemistry building": CLLocationCoordinate2D(latitude: 38.0340, longitude: -78.5078),
        "scott stadium": CLLocationCoordinate2D(latitude: 38.0313, longitude: -78.5156),
        "rotunda": CLLocationCoordinate2D(latitude: 38.0356, longitude: -78.5034),
        "grounds": CLLocationCoordinate2D(latitude: 38.0336, longitude: -78.5080)
    ]

    // Search and filter
    private let searchBar = UISearchBar()
    private var allItems: [LostItem] = []
    private var filteredItems: [LostItem] = []
    
    // Location for distance filtering
    private let userLocationManager = CLLocationManager()
    private var currentUserLocation: CLLocation?
    
    // Location type selector
    private let locationSegmentedControl = UISegmentedControl(items: ["Stored At", "Found At"])
    
    // Track which location type to display
    private enum LocationDisplayType {
        case storedAt
        case foundAt
    }
    private var currentLocationType: LocationDisplayType = .storedAt
    
    // Reference to the Post tab VC
    weak var postDelegate: PostItemViewController?

    // MARK: - Firestore (ready to enable later)
    // private let db = Firestore.firestore()
    // private var listener: ListenerRegistration?

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Map"
        view.backgroundColor = .systemBackground
        
        // Setup location manager for filtering
        setupUserLocationManager()
        
        // Setup search bar
        setupSearchBar()
        
        // Setup location segmented control
        setupLocationSegmentedControl()
        
        // 1) Build Google Map (centered near UVA by default)
        let camera = GMSCameraPosition(latitude: 38.0336, longitude: -78.5080, zoom: 13)
        mapView = GMSMapView(frame: .zero, camera: camera)
        mapView.settings.myLocationButton = true
        mapView.isMyLocationEnabled = true
        mapView.delegate = self
        mapView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapView)
        
        // Setup tap gesture on map to dismiss keyboard
        setupMapGestures()
        
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            
            locationSegmentedControl.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 8),
            locationSegmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            locationSegmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            locationSegmentedControl.heightAnchor.constraint(equalToConstant: 32),
            
            mapView.topAnchor.constraint(equalTo: locationSegmentedControl.bottomAnchor, constant: 8),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        // 2) Load and plot items
        loadItems()
        
        // 3) Listen for updates
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(itemsDidUpdate),
            name: .lostItemsDidUpdate,
            object: nil
        )
        
        // 4) Add filter button to navigation bar
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "line.3.horizontal.decrease.circle"),
            style: .plain,
            target: self,
            action: #selector(showFilterOptions)
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupUserLocationManager() {
        userLocationManager.delegate = self
        userLocationManager.desiredAccuracy = kCLLocationAccuracyBest
        userLocationManager.requestWhenInUseAuthorization()
        userLocationManager.startUpdatingLocation()
    }
    
    private func setupSearchBar() {
        searchBar.placeholder = "Search items..."
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.searchBarStyle = .minimal
        searchBar.returnKeyType = .done
        searchBar.enablesReturnKeyAutomatically = false
        view.addSubview(searchBar)
    }
    
    private func setupMapGestures() {
        // Tap gesture to dismiss keyboard (on the map area)
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        mapView.addGestureRecognizer(tap)
    }
    
    @objc private func dismissKeyboard() {
        searchBar.resignFirstResponder()
    }
    
    private func setupLocationSegmentedControl() {
        locationSegmentedControl.selectedSegmentIndex = 0
        locationSegmentedControl.translatesAutoresizingMaskIntoConstraints = false
        locationSegmentedControl.addTarget(self, action: #selector(locationTypeChanged), for: .valueChanged)
        view.addSubview(locationSegmentedControl)
    }
    
    @objc private func locationTypeChanged() {
        // Close any open preview when switching location type
        closeInfoWindow()
        
        currentLocationType = locationSegmentedControl.selectedSegmentIndex == 0 ? .storedAt : .foundAt
        print("Map: Switching to \(currentLocationType == .storedAt ? "Stored At" : "Found At") view")
        plotItems(filteredItems)
    }
    
    @objc private func itemsDidUpdate() {
        print("Map: Items updated notification received")
        DispatchQueue.main.async {
            self.loadItems()
        }
    }
    
    @objc private func showFilterOptions() {
        let alert = UIAlertController(title: "Filter Items", message: "Choose a filter", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Show All", style: .default) { [weak self] _ in
            self?.applyFilter(nil)
        })
        
        // Time submenu
        alert.addAction(UIAlertAction(title: "Time", style: .default) { [weak self] _ in
            self?.showTimeFilterOptions()
        })
        
        // Location submenu
        alert.addAction(UIAlertAction(title: "Location", style: .default) { [weak self] _ in
            self?.showLocationFilterOptions()
        })
        
        // Status submenu
        alert.addAction(UIAlertAction(title: "Status", style: .default) { [weak self] _ in
            self?.showStatusFilterOptions()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        
        present(alert, animated: true)
    }
    
    private func showTimeFilterOptions() {
        let alert = UIAlertController(title: "Filter by Time", message: "Choose time period", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Today", style: .default) { [weak self] _ in
            self?.applyFilter(.today)
        })
        
        alert.addAction(UIAlertAction(title: "This Week", style: .default) { [weak self] _ in
            self?.applyFilter(.thisWeek)
        })
        
        alert.addAction(UIAlertAction(title: "This Month", style: .default) { [weak self] _ in
            self?.applyFilter(.thisMonth)
        })
        
        alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in
            self?.showFilterOptions()
        })
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        
        present(alert, animated: true)
    }
    
    private func showStatusFilterOptions() {
        let alert = UIAlertController(title: "Filter by Status", message: "Choose claim status", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Unclaimed", style: .default) { [weak self] _ in
            self?.applyFilter(.unclaimed)
        })
        
        alert.addAction(UIAlertAction(title: "Pending", style: .default) { [weak self] _ in
            self?.applyFilter(.pending)
        })
        
        alert.addAction(UIAlertAction(title: "Claimed", style: .default) { [weak self] _ in
            self?.applyFilter(.claimed)
        })
        
        alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in
            self?.showFilterOptions()
        })
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        
        present(alert, animated: true)
    }
    
    private func showLocationFilterOptions() {
        guard currentUserLocation != nil else {
            let alert = UIAlertController(
                title: "Location Required",
                message: "Please enable location services to use location-based filtering.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        let alert = UIAlertController(title: "Filter by Distance", message: "Choose maximum distance", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Within 1000 ft", style: .default) { [weak self] _ in
            self?.applyFilter(.within1000Feet)
        })
        
        alert.addAction(UIAlertAction(title: "Within 1 mile", style: .default) { [weak self] _ in
            self?.applyFilter(.within1Mile)
        })
        
        alert.addAction(UIAlertAction(title: "Within 5 miles", style: .default) { [weak self] _ in
            self?.applyFilter(.within5Miles)
        })
        
        alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in
            self?.showFilterOptions()
        })
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        
        present(alert, animated: true)
    }
    
    private enum FilterType {
        case today
        case thisWeek
        case thisMonth
        case within1000Feet
        case within1Mile
        case within5Miles
        case unclaimed
        case pending
        case claimed
    }
    
    private func applyFilter(_ filter: FilterType?) {
        // Close any open preview when filtering
        closeInfoWindow()
        
        let items = LostItemsManager.shared.allItems
        
        guard let filter = filter else {
            filteredItems = items
            plotItems(filteredItems)
            return
        }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let now = Date()
        
        filteredItems = items.filter { item in
            switch filter {
            case .today:
                guard let itemDate = dateFormatter.date(from: item.date) else { return false }
                return Calendar.current.isDateInToday(itemDate)
                
            case .thisWeek:
                guard let itemDate = dateFormatter.date(from: item.date) else { return false }
                let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: now)!
                return itemDate >= weekAgo
                
            case .thisMonth:
                guard let itemDate = dateFormatter.date(from: item.date) else { return false }
                let monthAgo = Calendar.current.date(byAdding: .month, value: -1, to: now)!
                return itemDate >= monthAgo
                
            case .within1000Feet:
                return self.isItemWithinDistance(item, maxDistance: 304.8) // 1000 ft in meters
                
            case .within1Mile:
                return self.isItemWithinDistance(item, maxDistance: 1609.34) // 1 mile in meters
                
            case .within5Miles:
                return self.isItemWithinDistance(item, maxDistance: 8046.72) // 5 miles in meters
                
            case .unclaimed:
                return item.claimStatus == .unclaimed
                
            case .pending:
                return item.claimStatus == .pending
                
            case .claimed:
                return item.claimStatus == .claimed
            }
        }
        
        plotItems(filteredItems)
    }
    
    private func isItemWithinDistance(_ item: LostItem, maxDistance: Double) -> Bool {
        guard let userLocation = currentUserLocation else { return false }
        
        // Check stored location first
        if let lat = item.storedAtLatitude, let lon = item.storedAtLongitude {
            let itemLocation = CLLocation(latitude: lat, longitude: lon)
            let distance = userLocation.distance(from: itemLocation)
            if distance <= maxDistance {
                return true
            }
        }
        
        // Also check found location if it exists
        if let lat = item.foundAtLatitude, let lon = item.foundAtLongitude {
            let itemLocation = CLLocation(latitude: lat, longitude: lon)
            let distance = userLocation.distance(from: itemLocation)
            if distance <= maxDistance {
                return true
            }
        }
        
        return false
    }

    // MARK: - Load and plot items

    private func loadItems() {
        print("Map: Loading items...")
        allItems = LostItemsManager.shared.allItems
        filteredItems = allItems
        plotItems(filteredItems)
    }
    
    private func plotItems(_ items: [LostItem]) {
        // Clear existing markers
        mapView.clear()
        markerItemMap.removeAll()
        
        guard !items.isEmpty else {
            print("Map: No items found, centering on Charlottesville")
            let uvaCenter = CLLocationCoordinate2D(latitude: 38.0336, longitude: -78.5080)
            mapView.animate(toLocation: uvaCenter)
            mapView.animate(toZoom: 13)
            return
        }
        
        var firstCoordinate: CLLocationCoordinate2D?
        let locationType = currentLocationType
        
        // Plot all items based on selected location type
        for item in items {
            let (locationName, lat, lon): (String, Double?, Double?)
            
            switch locationType {
            case .storedAt:
                locationName = item.storedAtLocation
                lat = item.storedAtLatitude
                lon = item.storedAtLongitude
                print("Map: Plotting \(item.title) at stored location: \(locationName)")
                
            case .foundAt:
                // Skip items without a found at location
                guard let foundAtLoc = item.foundAtLocation else {
                    print("Map: Skipping \(item.title) - no found at location")
                    continue
                }
                locationName = foundAtLoc
                lat = item.foundAtLatitude
                lon = item.foundAtLongitude
                print("Map: Plotting \(item.title) at found location: \(locationName)")
            }
            
            let snippet = "\(item.description)\n• \(item.date)"
            
            // Use stored coordinates if available
            if let latitude = lat, let longitude = lon {
                let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                let marker = dropPin(title: item.title, snippet: snippet, at: coord, item: item)
                
                // Store reference for info window
                markerItemMap[marker] = item
                
                if firstCoordinate == nil {
                    firstCoordinate = coord
                }
            } else {
                // Fallback to geocoding for old items without coordinates
                geocodeAndPin(locationName: locationName,
                             title: item.title,
                             snippet: snippet,
                             item: item,
                             centerOnly: false,
                             completion: { coord in
                    if firstCoordinate == nil {
                        firstCoordinate = coord
                    }
                })
            }
        }
        
        // Center on first item
        if let coord = firstCoordinate {
            mapView.animate(toLocation: coord)
            mapView.animate(toZoom: 14)
        }
    }

    // MARK: - Geocoding + pin

    private func geocodeAndPin(locationName: String,
                               title: String,
                               snippet: String,
                               item: LostItem,
                               centerOnly: Bool = false,
                               completion: ((CLLocationCoordinate2D?) -> Void)?) {
        // Check cache first
        if let cached = geocodeCache[locationName] {
            if centerOnly {
                mapView.animate(toLocation: cached)
                mapView.animate(toZoom: 15)
            } else {
                let marker = dropPin(title: title, snippet: snippet, at: cached, item: item)
                markerItemMap[marker] = item
            }
            completion?(cached)
            return
        }
        
        // Check common locations (case-insensitive)
        let normalizedName = locationName.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if let commonCoord = commonLocations[normalizedName] {
            print("Map: Using preset coordinates for '\(locationName)'")
            geocodeCache[locationName] = commonCoord
            
            if centerOnly {
                mapView.animate(toLocation: commonCoord)
                mapView.animate(toZoom: 15)
            } else {
                let marker = dropPin(title: title, snippet: snippet, at: commonCoord, item: item)
                markerItemMap[marker] = item
            }
            completion?(commonCoord)
            return
        }

        // Try geocoding with Apple's service
        print("Map: Geocoding '\(locationName)' with Apple CLGeocoder...")
        geocoder.geocodeAddressString("\(locationName), Charlottesville, VA") { [weak self] placemarks, error in
            guard let self = self else { completion?(nil); return }
            
            if let error = error {
                let nsError = error as NSError
                if nsError.domain == kCLErrorDomain as String && nsError.code == 8 {
                    print("Map: Geocoding rate limited/network error for '\(locationName)' - using UVA default")
                } else {
                    print("Map: Geocoding error for '\(locationName)': \(error.localizedDescription)")
                }
                
                // Fallback to UVA center
                let fallback = CLLocationCoordinate2D(latitude: 38.0336, longitude: -78.5080)
                self.geocodeCache[locationName] = fallback
                
                if centerOnly {
                    self.mapView.animate(toLocation: fallback)
                    self.mapView.animate(toZoom: 14)
                } else {
                    let marker = self.dropPin(title: title, snippet: snippet, at: fallback, item: item)
                    self.markerItemMap[marker] = item
                }
                completion?(fallback)
                return
            }
            
            guard let coord = placemarks?.first?.location?.coordinate else {
                print("Map: No coordinates found for '\(locationName)' - using UVA default")
                let fallback = CLLocationCoordinate2D(latitude: 38.0336, longitude: -78.5080)
                self.geocodeCache[locationName] = fallback
                
                if !centerOnly {
                    let marker = self.dropPin(title: title, snippet: snippet, at: fallback, item: item)
                    self.markerItemMap[marker] = item
                }
                completion?(fallback)
                return
            }

            print("Map: Geocoded '\(locationName)' to (\(coord.latitude), \(coord.longitude))")
            self.geocodeCache[locationName] = coord

            if centerOnly {
                self.mapView.animate(toLocation: coord)
                self.mapView.animate(toZoom: 15)
            } else {
                let marker = self.dropPin(title: title, snippet: snippet, at: coord, item: item)
                self.markerItemMap[marker] = item
            }

            completion?(coord)
        }
    }

    @discardableResult
    private func dropPin(title: String, snippet: String, at coord: CLLocationCoordinate2D, item: LostItem) -> GMSMarker {
        let marker = GMSMarker(position: coord)
        marker.title = title
        marker.snippet = snippet
        marker.userData = item  // Store item for later reference
        marker.map = mapView
        return marker
    }
}

// MARK: - GMSMapViewDelegate
extension MapViewController: GMSMapViewDelegate {
    func mapView(_ mapView: GMSMapView, didTap marker: GMSMarker) -> Bool {
        // Get the item associated with this marker
        guard let item = markerItemMap[marker] else {
            return false  // Use default behavior
        }
        
        // Show custom info window
        showInfoWindow(for: item, at: marker.position)
        
        return true  // Prevent default info window
    }
    
    private func showInfoWindow(for item: LostItem, at position: CLLocationCoordinate2D) {
        // Close any existing info window first
        closeInfoWindowImmediately()
        
        // Create a custom view for the info window
        let infoView = UIView()
        infoView.backgroundColor = .systemBackground
        infoView.layer.cornerRadius = 12
        infoView.layer.shadowColor = UIColor.black.cgColor
        infoView.layer.shadowOffset = CGSize(width: 0, height: 2)
        infoView.layer.shadowRadius = 8
        infoView.layer.shadowOpacity = 0.3
        infoView.translatesAutoresizingMaskIntoConstraints = false
        
        // Apply opacity for claimed items
        if item.claimStatus == .claimed {
            infoView.alpha = 0.7
        }
        
        // Image view
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.backgroundColor = .systemGray6
        imageView.translatesAutoresizingMaskIntoConstraints = false
        
        // Load image if available - use preview image
        if let imageURL = item.previewImageURL, let url = URL(string: imageURL) {
            URLSession.shared.dataTask(with: url) { data, _, _ in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        imageView.image = image
                    }
                }
            }.resume()
        } else {
            imageView.image = UIImage(systemName: "photo")
            imageView.tintColor = .systemGray3
        }
        
        // Title label with verified badge
        let titleStackView = UIStackView()
        titleStackView.axis = .horizontal
        titleStackView.spacing = 8
        titleStackView.alignment = .top  // Align with close button at top
        titleStackView.translatesAutoresizingMaskIntoConstraints = false
        
        let titleLabel = UILabel()
        titleLabel.text = item.title
        titleLabel.font = .systemFont(ofSize: 18, weight: .bold)
        titleLabel.numberOfLines = 2
        // Allow title to compress/truncate to make room for badge
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        
        titleStackView.addArrangedSubview(titleLabel)
        
        // Verified badge
        if item.isVerifiedUVA {
            let verifiedBadge = UIButton(type: .system)
            verifiedBadge.setTitle("✓ UVA", for: .normal)
            verifiedBadge.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            verifiedBadge.setTitleColor(.systemBlue, for: .normal)
            verifiedBadge.backgroundColor = .systemBlue.withAlphaComponent(0.15)
            verifiedBadge.layer.cornerRadius = 10
            verifiedBadge.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            // Badge should never compress - always show fully
            verifiedBadge.setContentHuggingPriority(.required, for: .horizontal)
            verifiedBadge.setContentCompressionResistancePriority(.required, for: .horizontal)
            verifiedBadge.addTarget(self, action: #selector(showVerifiedMessage), for: .touchUpInside)
            titleStackView.addArrangedSubview(verifiedBadge)
        }
        
        // Claim status label
        let statusLabel = UILabel()
        statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        
        switch item.claimStatus {
        case .unclaimed:
            statusLabel.text = "🔓 Unclaimed"
            statusLabel.textColor = .systemGreen
        case .pending:
            statusLabel.text = "⏱ Pending Claim"
            statusLabel.textColor = .systemYellow
        case .claimed:
            statusLabel.text = "✓ Claimed"
            statusLabel.textColor = .systemGray
        }
        
        // Description label
        let descLabel = UILabel()
        descLabel.text = item.description
        descLabel.font = .systemFont(ofSize: 14)
        descLabel.textColor = .secondaryLabel
        descLabel.numberOfLines = 3
        descLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Location labels
        let storedLocationLabel = UILabel()
        storedLocationLabel.text = "📦 Stored: \(item.storedAtLocation)"
        storedLocationLabel.font = .systemFont(ofSize: 12)
        storedLocationLabel.textColor = .systemBlue
        storedLocationLabel.numberOfLines = 0
        storedLocationLabel.translatesAutoresizingMaskIntoConstraints = false
        
        let foundLocationLabel = UILabel()
        if let foundAt = item.foundAtLocation {
            foundLocationLabel.text = "📍 Found: \(foundAt)"
        } else {
            foundLocationLabel.text = "📍 Found: (not specified)"
            foundLocationLabel.alpha = 0.5
        }
        foundLocationLabel.font = .systemFont(ofSize: 12)
        foundLocationLabel.textColor = .systemBlue
        foundLocationLabel.numberOfLines = 0
        foundLocationLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Date label
        let dateLabel = UILabel()
        dateLabel.text = "📅 \(item.date)"
        dateLabel.font = .systemFont(ofSize: 12)
        dateLabel.textColor = .systemGray
        dateLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // View Details button
        let viewDetailsButton = UIButton(type: .system)
        viewDetailsButton.setTitle("View Full Details", for: .normal)
        viewDetailsButton.backgroundColor = .systemBlue
        viewDetailsButton.setTitleColor(.white, for: .normal)
        viewDetailsButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        viewDetailsButton.layer.cornerRadius = 8
        viewDetailsButton.translatesAutoresizingMaskIntoConstraints = false
        viewDetailsButton.addTarget(self, action: #selector(viewDetailsButtonTapped), for: .touchUpInside)
        viewDetailsButton.tag = item.documentID?.hashValue ?? 0
        
        // Close button
        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = .systemGray3
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(self, action: #selector(closeInfoWindow), for: .touchUpInside)
        
        // Add to view hierarchy
        infoView.addSubview(imageView)
        infoView.addSubview(titleStackView)
        infoView.addSubview(statusLabel)
        infoView.addSubview(descLabel)
        infoView.addSubview(storedLocationLabel)
        infoView.addSubview(foundLocationLabel)
        infoView.addSubview(dateLabel)
        infoView.addSubview(closeButton)
        infoView.addSubview(viewDetailsButton)
        
        view.addSubview(infoView)
        
        var constraints = [
            infoView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            infoView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            infoView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            infoView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            
            imageView.topAnchor.constraint(equalTo: infoView.topAnchor, constant: 12),
            imageView.leadingAnchor.constraint(equalTo: infoView.leadingAnchor, constant: 12),
            imageView.widthAnchor.constraint(equalToConstant: 80),
            imageView.heightAnchor.constraint(equalToConstant: 80),
            
            closeButton.topAnchor.constraint(equalTo: infoView.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: infoView.trailingAnchor, constant: -12),
            closeButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.heightAnchor.constraint(equalToConstant: 28),
            
            titleStackView.topAnchor.constraint(equalTo: infoView.topAnchor, constant: 12),
            titleStackView.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 12),
            titleStackView.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -8),
            
            statusLabel.topAnchor.constraint(equalTo: titleStackView.bottomAnchor, constant: 4),
            statusLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 12),
            statusLabel.trailingAnchor.constraint(equalTo: infoView.trailingAnchor, constant: -12),
            
            descLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 4),
            descLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 12),
            descLabel.trailingAnchor.constraint(equalTo: infoView.trailingAnchor, constant: -12),
            
            storedLocationLabel.topAnchor.constraint(greaterThanOrEqualTo: imageView.bottomAnchor, constant: 8),
            storedLocationLabel.topAnchor.constraint(greaterThanOrEqualTo: descLabel.bottomAnchor, constant: 8),
            storedLocationLabel.leadingAnchor.constraint(equalTo: infoView.leadingAnchor, constant: 12),
            storedLocationLabel.trailingAnchor.constraint(equalTo: infoView.trailingAnchor, constant: -12),
            
            foundLocationLabel.topAnchor.constraint(equalTo: storedLocationLabel.bottomAnchor, constant: 4),
            foundLocationLabel.leadingAnchor.constraint(equalTo: infoView.leadingAnchor, constant: 12),
            foundLocationLabel.trailingAnchor.constraint(equalTo: infoView.trailingAnchor, constant: -12),
            
            dateLabel.topAnchor.constraint(equalTo: foundLocationLabel.bottomAnchor, constant: 4),
            dateLabel.leadingAnchor.constraint(equalTo: infoView.leadingAnchor, constant: 12),
            
            viewDetailsButton.topAnchor.constraint(equalTo: dateLabel.bottomAnchor, constant: 12),
            viewDetailsButton.leadingAnchor.constraint(equalTo: infoView.leadingAnchor, constant: 12),
            viewDetailsButton.trailingAnchor.constraint(equalTo: infoView.trailingAnchor, constant: -12),
            viewDetailsButton.heightAnchor.constraint(equalToConstant: 40),
            viewDetailsButton.bottomAnchor.constraint(equalTo: infoView.bottomAnchor, constant: -12)
        ]
        
        NSLayoutConstraint.activate(constraints)
        
        // Tag for later removal and store item reference
        infoView.tag = 9999
        infoView.accessibilityLabel = item.documentID
        
        // Animate in
        let initialAlpha = item.claimStatus == .claimed ? 0.0 : 0.0
        let finalAlpha = item.claimStatus == .claimed ? 0.7 : 1.0
        infoView.alpha = initialAlpha
        infoView.transform = CGAffineTransform(translationX: 0, y: 50)
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            infoView.alpha = finalAlpha
            infoView.transform = .identity
        }
        
        // Center map on marker
        mapView.animate(toLocation: position)
    }
    
    @objc private func showVerifiedMessage() {
        let alert = UIAlertController(
            title: "Verified User",
            message: "This post was made by a verified UVA faculty, staff, or student.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    @objc private func viewDetailsButtonTapped(_ sender: UIButton) {
        // Find the info window and get the item ID
        guard let infoView = view.viewWithTag(9999),
              let itemID = infoView.accessibilityLabel,
              let item = allItems.first(where: { $0.documentID == itemID }) else {
            return
        }
        
        closeInfoWindow()
        let detailVC = ItemDetailViewController(item: item)
        navigationController?.pushViewController(detailVC, animated: true)
    }
    
    private func submitClaim(for item: LostItem) {
        guard let currentUserEmail = Auth.auth().currentUser?.email,
              let posterEmail = item.posterEmail,
              let itemID = item.documentID else {
            showAlert(title: "Error", message: "Unable to submit claim. Please try again.")
            return
        }
        
        let db = Firestore.firestore()
        
        // Create claim request
        let claimData: [String: Any] = [
            "itemID": itemID,
            "itemTitle": item.title,
            "claimerEmail": currentUserEmail,
            "posterEmail": posterEmail,
            "status": "pending",
            "timestamp": FieldValue.serverTimestamp()
        ]
        
        db.collection("claimRequests").addDocument(data: claimData) { [weak self] error in
            if let error = error {
                print("Error submitting claim: \(error.localizedDescription)")
                self?.showAlert(title: "Error", message: "Failed to submit claim. Please try again.")
                return
            }
            
            // Update item status to pending
            db.collection("lostItems").document(itemID).updateData([
                "claimStatus": ClaimStatus.pending.rawValue
            ]) { error in
                if let error = error {
                    print("Error updating item status: \(error.localizedDescription)")
                }
                
                print("Claim submitted successfully")
                self?.showAlert(title: "Success", message: "Your claim has been submitted!")
                self?.closeInfoWindow()
                
                // Refresh items
                NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
            }
        }
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    @objc private func closeInfoWindow() {
        // Find and remove the info window with animation
        if let infoView = view.viewWithTag(9999) {
            UIView.animate(withDuration: 0.2, animations: {
                infoView.alpha = 0
                infoView.transform = CGAffineTransform(translationX: 0, y: 50)
            }) { _ in
                infoView.removeFromSuperview()
            }
        }
    }
    
    private func closeInfoWindowImmediately() {
        // Find and remove the info window immediately (no animation)
        if let infoView = view.viewWithTag(9999) {
            infoView.removeFromSuperview()
        }
    }
}

// MARK: - UISearchBarDelegate
extension MapViewController: UISearchBarDelegate {
    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        searchBar.showsCancelButton = true
    }
    
    func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
        searchBar.showsCancelButton = false
    }
    
    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
    
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        // Close any open preview when searching
        closeInfoWindow()
        
        if searchText.isEmpty {
            filteredItems = allItems
        } else {
            filteredItems = allItems.filter { item in
                item.title.localizedCaseInsensitiveContains(searchText) ||
                item.description.localizedCaseInsensitiveContains(searchText) ||
                item.storedAtLocation.localizedCaseInsensitiveContains(searchText) ||
                (item.foundAtLocation?.localizedCaseInsensitiveContains(searchText) ?? false)
            }
        }
        plotItems(filteredItems)
    }
    
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}

// MARK: - PostItemViewControllerDelegate
extension MapViewController: PostItemViewControllerDelegate {
    func postItemViewController(_ vc: PostItemViewController, didPostItem item: LostItem) {
        print("Map: Delegate received new item '\(item.title)'")
        // The item is already added to LostItemsManager in PostItemViewController
        // The notification will trigger loadItems() which will plot it
        // No need to manually geocode here to avoid duplicate pins
    }
}

// MARK: - CLLocationManagerDelegate
extension MapViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last {
            currentUserLocation = location
            // Stop updating once we have a location
            userLocationManager.stopUpdatingLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            userLocationManager.startUpdatingLocation()
        case .denied, .restricted:
            print("Location access denied")
        case .notDetermined:
            userLocationManager.requestWhenInUseAuthorization()
        @unknown default:
            break
        }
    }
}
