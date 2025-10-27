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
// import FirebaseFirestore   // <-- uncomment when switching to Firestore

final class MapViewController: UIViewController {

    // MARK: - Map & helpers
    private var mapView: GMSMapView!
    private let geocoder = CLGeocoder()
    private var geocodeCache: [String: CLLocationCoordinate2D] = [:]

    // Floating button
    private let postButton = UIButton(type: .system)
    
    // Reference to the Post tab VC so the floating button can use it
    weak var postDelegate: PostItemViewController?
    
    private var authListener: AuthStateDidChangeListenerHandle?

    // MARK: - Firestore (ready to enable later)
    // private let db = Firestore.firestore()
    // private var listener: ListenerRegistration?

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Map"
        view.backgroundColor = .systemBackground
        
        // 1) Build Google Map (centered near UVA by default)
        let camera = GMSCameraPosition(latitude: 38.0336, longitude: -78.5080, zoom: 13)
        mapView = GMSMapView(frame: .zero, camera: camera)
        mapView.settings.myLocationButton = true
        mapView.isMyLocationEnabled = true
        mapView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapView)
        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        // 2) Load and plot items
        loadItems()

        // 3) Add the floating "+ Post Item" button
        setupPostButton()
        
        // 4) Listen for updates
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(itemsDidUpdate),
            name: .lostItemsDidUpdate,
            object: nil
        )
        
        // 5) Listen for auth changes
        wireAuthListener()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Update button state
        updatePostButton(for: Auth.auth().currentUser)
    }
    
    deinit {
        if let h = authListener { Auth.auth().removeStateDidChangeListener(h) }
        NotificationCenter.default.removeObserver(self)
    }
    
    private func wireAuthListener() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            self?.updatePostButton(for: user)
        }
    }
    
    private func updatePostButton(for user: User?) {
        let isLoggedIn = user != nil
        postButton.isEnabled = isLoggedIn
        
        if isLoggedIn {
            postButton.backgroundColor = .systemOrange
            postButton.alpha = 1.0
            postButton.layer.shadowOpacity = 0.4
        } else {
            postButton.backgroundColor = .systemGray4
            postButton.alpha = 0.6
            postButton.layer.shadowOpacity = 0
        }
    }
    
    @objc private func itemsDidUpdate() {
        print("📢 Map: Items updated notification received")
        DispatchQueue.main.async {
            self.loadItems()
        }
    }

    // MARK: - Floating Post Button

    private func setupPostButton() {
        postButton.setTitle("+ Post Item", for: .normal)
        postButton.setTitleColor(.white, for: .normal)
        postButton.backgroundColor = .systemOrange
        postButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        postButton.layer.cornerRadius = 28
        postButton.contentEdgeInsets = UIEdgeInsets(top: 14, left: 20, bottom: 14, right: 20)

        // Enhanced shadow for modern floating look
        postButton.layer.shadowColor = UIColor.orange.cgColor
        postButton.layer.shadowOpacity = 0.4
        postButton.layer.shadowRadius = 12
        postButton.layer.shadowOffset = CGSize(width: 0, height: 4)

        postButton.translatesAutoresizingMaskIntoConstraints = false
        postButton.addTarget(self, action: #selector(postButtonTapped), for: .touchUpInside)
        
        // Add press animation
        postButton.addTarget(self, action: #selector(buttonPressed(_:)), for: [.touchDown, .touchDragEnter])
        postButton.addTarget(self, action: #selector(buttonReleased(_:)), for: [.touchUpInside, .touchUpOutside, .touchDragExit, .touchCancel])

        view.addSubview(postButton)

        NSLayoutConstraint.activate([
            postButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            postButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            postButton.heightAnchor.constraint(equalToConstant: 56),
            postButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 150)
        ])
    }
    
    @objc private func buttonPressed(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1) {
            sender.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        }
    }
    
    @objc private func buttonReleased(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1) {
            sender.transform = .identity
        }
    }

    @objc private func postButtonTapped() {
        // Check authentication
        guard Auth.auth().currentUser != nil else {
            // Switch to Profile tab to prompt login
            if let tabController = tabBarController {
                tabController.selectedIndex = 0
            }
            return
        }
        
        // Use the existing Post tab VC if available
        if postDelegate != nil {
            // Switch to the Post tab
            if let tabController = tabBarController {
                tabController.selectedIndex = 1
            }
        } else {
            // Fallback: present modal (this should rarely happen)
            let postVC = PostItemViewController()
            postVC.delegate = self
            let nav = UINavigationController(rootViewController: postVC)
            present(nav, animated: true)
        }
    }

    // MARK: - Load and plot items

    private func loadItems() {
        print("🗺️ Map: Loading items...")
        mapView.clear()
        
        let items = LostItemsManager.shared.allItems
        print("🗺️ Map: Found \(items.count) items to plot")
        
        // Plot all items
        for item in items {
            print("🗺️ Map: Plotting \(item.title) at \(item.location)")
            let snippet = "\(item.description)\n• \(item.location) • \(item.date)"
            geocodeAndPin(locationName: item.location,
                          title: item.title,
                          snippet: snippet,
                          completion: nil)
        }

        // Center map on the first item (once geocoded), or default to Charlottesville
        if let first = items.first {
            geocodeAndPin(locationName: first.location,
                          title: "",
                          snippet: "",
                          centerOnly: true,
                          completion: nil)
        } else {
            // No items, center on Charlottesville/UVA by default
            print("🗺️ Map: No items found, centering on Charlottesville")
            let uvaCenter = CLLocationCoordinate2D(latitude: 38.0336, longitude: -78.5080)
            mapView.animate(toLocation: uvaCenter)
            mapView.animate(toZoom: 13)
        }
    }

    // MARK: - Geocoding + pin

    private func geocodeAndPin(locationName: String,
                               title: String,
                               snippet: String,
                               centerOnly: Bool = false,
                               completion: ((CLLocationCoordinate2D?) -> Void)?) {
        // If we've geocoded this string before, reuse coords
        if let cached = geocodeCache[locationName] {
            if centerOnly {
                mapView.animate(toLocation: cached)
                mapView.animate(toZoom: 15)
            } else {
                dropPin(title: title, snippet: snippet, at: cached)
            }
            completion?(cached)
            return
        }

        geocoder.geocodeAddressString(locationName) { [weak self] placemarks, error in
            guard let self = self else { completion?(nil); return }
            if let error = error {
                print("❌ Map: Geocoding error for '\(locationName)': \(error.localizedDescription)")
                completion?(nil)
                return
            }
            guard let coord = placemarks?.first?.location?.coordinate else {
                print("⚠️ Map: No coordinates found for '\(locationName)'")
                completion?(nil)
                return
            }

            print("✅ Map: Geocoded '\(locationName)' to (\(coord.latitude), \(coord.longitude))")
            self.geocodeCache[locationName] = coord

            if centerOnly {
                self.mapView.animate(toLocation: coord)
                self.mapView.animate(toZoom: 15)
            } else {
                self.dropPin(title: title, snippet: snippet, at: coord)
                // Optional: center map on newly added item
                self.mapView.animate(toLocation: coord)
                self.mapView.animate(toZoom: 15)
            }

            completion?(coord)
        }
    }

    private func dropPin(title: String, snippet: String, at coord: CLLocationCoordinate2D) {
        let marker = GMSMarker(position: coord)
        marker.title = title
        marker.snippet = snippet
        marker.map = mapView
    }
}

// MARK: - PostItemViewControllerDelegate
extension MapViewController: PostItemViewControllerDelegate {
    func postItemViewController(_ vc: PostItemViewController, didPostItem item: LostItem) {
        print("📝 Map: Delegate received new item '\(item.title)'")
        // The item is already added to LostItemsManager in PostItemViewController
        // The notification will trigger loadItems() which will plot it
        // No need to manually geocode here to avoid duplicate pins
    }
}
