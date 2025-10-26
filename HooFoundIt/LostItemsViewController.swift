//
//  LostItemsViewController.swift
//  HooFoundIt
//
//  Shows a Google Map with pins for lost items.
//  Uses dummy items that are geocoded by their location name.
//  Switch to Firestore later by enabling the commented listener block.
//

import UIKit
import GoogleMaps
import CoreLocation
// import FirebaseFirestore   // <-- uncomment when switching to Firestore

// MARK: - Model (kept simple to match your current dummy data)
struct LostItem {
    let title: String
    let description: String
    let location: String   // e.g., "Alderman Library"
    let date: String       // e.g., "2024-12-18"
}

final class LostItemsViewController: UIViewController {

    // MARK: - Dummy data (your original list)
    private let dummyItems = [
        LostItem(title: "iPhone 15 Pro", description: "Lost near Alderman Library. Black case with UVA sticker.", location: "Alderman Library", date: "2024-12-18"),
        LostItem(title: "MacBook Air", description: "Silver MacBook Air with stickers on the back. Last seen in Clemons.", location: "Clemons Library", date: "2024-12-17"),
        LostItem(title: "AirPods Pro", description: "White AirPods Pro in black case. Lost during basketball game.", location: "Mem Gym", date: "2024-12-16"),
        LostItem(title: "UVA Hoodie", description: "Navy blue UVA hoodie with orange lettering. Size L.", location: "Newcomb Hall", date: "2024-12-15"),
        LostItem(title: "Water Bottle", description: "Hydro Flask water bottle, navy blue with UVA logo.", location: "Clark Hall", date: "2024-12-14"),
        LostItem(title: "Textbook", description: "Calculus textbook by Stewart. 8th edition.", location: "Chemistry Building", date: "2024-12-13"),
        LostItem(title: "Keys", description: "Keychain with UVA lanyard and 3 keys. Car key fob included.", location: "Rice Hall", date: "2024-12-12"),
        LostItem(title: "Wallet", description: "Brown leather wallet with student ID and credit cards.", location: "Scott Stadium", date: "2024-12-11")
    ]

    // MARK: - Map & helpers
    private var mapView: GMSMapView!
    private let geocoder = CLGeocoder()
    private var geocodeCache: [String: CLLocationCoordinate2D] = [:]

    // MARK: - Firestore (ready to enable later)
    // private let db = Firestore.firestore()
    // private var listener: ListenerRegistration?

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Lost Items"
        view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = .init(barButtonSystemItem: .close,
                                                 target: self,
                                                 action: #selector(close))

        // 1) Build a simple Google Map (centered near UVA by default)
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

        // 2) Plot your current dummy items by geocoding their location names
        plotDummyItems()

        // === Switch to Firestore later (comment out plotDummyItems(), enable below) ===
        /*
        listener = db.collection("lostItems")
            .order(by: "createdAt", descending: true)
            .limit(to: 300)
            .addSnapshotListener { [weak self] snap, _ in
                guard let self = self, let docs = snap?.documents else { return }
                self.mapView.clear()
                for d in docs {
                    let data = d.data()
                    // Prefer stored coordinates
                    if let lat = data["lat"] as? CLLocationDegrees,
                       let lng = data["lng"] as? CLLocationDegrees {
                        let coord = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                        let title = (data["title"] as? String) ?? "Lost item"
                        let desc = (data["description"] as? String) ?? ""
                        let locationName = data["locationName"] as? String
                        let dateText = (data["createdAt"] as? Timestamp).map {
                            DateFormatter.localizedString(from: $0.dateValue(), dateStyle: .short, timeStyle: .short)
                        }
                        let snippet = [desc, [locationName, dateText].compactMap{$0}.joined(separator: " • ")]
                            .filter{ !$0.isEmpty }.joined(separator: "\n")
                        self.dropPin(title: title, snippet: snippet, at: coord)
                        continue
                    }
                    // Optional: if only a location string is saved, geocode once and write back lat/lng:
                    if let locName = data["locationName"] as? String, !locName.isEmpty {
                        self.geocodeAndPin(locationName: locName,
                                           title: (data["title"] as? String) ?? "Lost item",
                                           snippet: (data["description"] as? String) ?? "") { coord in
                            guard let coord else { return }
                            self.db.collection("lostItems").document(d.documentID).setData([
                                "lat": coord.latitude, "lng": coord.longitude
                            ], merge: true)
                        }
                    }
                }
            }
        */
    }

    @objc private func close() {
        // listener?.remove()  // when using Firestore
        dismiss(animated: true)
    }

    // MARK: - Dummy plotting
    private func plotDummyItems() {
        mapView.clear()
        for item in dummyItems {
            let snippet = "\(item.description)\n• \(item.location) • \(item.date)"
            geocodeAndPin(locationName: item.location, title: item.title, snippet: snippet, completion: nil)
        }
        // Optionally center on the first item once it resolves
        if let first = dummyItems.first {
            geocodeAndPin(locationName: first.location, title: "", snippet: "", centerOnly: true, completion: nil)
        }
    }

    // MARK: - Geocoding + pin
    private func geocodeAndPin(locationName: String,
                               title: String,
                               snippet: String,
                               centerOnly: Bool = false,
                               completion: ((CLLocationCoordinate2D?) -> Void)?) {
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

        geocoder.geocodeAddressString(locationName) { [weak self] placemarks, _ in
            guard let self = self else { completion?(nil); return }
            guard let coord = placemarks?.first?.location?.coordinate else { completion?(nil); return }
            self.geocodeCache[locationName] = coord
            if centerOnly {
                self.mapView.animate(toLocation: coord)
                self.mapView.animate(toZoom: 15)
            } else {
                self.dropPin(title: title, snippet: snippet, at: coord)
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

