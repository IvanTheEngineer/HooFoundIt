//
//  LostItem.swift
//  HooFoundIt
//
//  Simple model shared between map + post flows.
//

import Foundation
import FirebaseFirestore

struct LostItem {
    let title: String
    let description: String
    let location: String   // human-readable location text
    let date: String       // "yyyy-MM-dd"
    let contact: String?
    let imageURL: String?
    let documentID: String?  // Firestore document ID
    let latitude: Double?    // GPS latitude
    let longitude: Double?   // GPS longitude
    
    init(title: String, description: String, location: String, date: String, contact: String? = nil, imageURL: String? = nil, documentID: String? = nil, latitude: Double? = nil, longitude: Double? = nil) {
        self.title = title
        self.description = description
        self.location = location
        self.date = date
        self.contact = contact
        self.imageURL = imageURL
        self.documentID = documentID
        self.latitude = latitude
        self.longitude = longitude
    }
    
    var id: String { 
        if let docID = documentID {
            return docID
        }
        return "\(title)-\(location)-\(date)"
    }
}

// This lets PostItemViewController tell whoever presented it
// "here's the item the user just submitted".
protocol PostItemViewControllerDelegate: AnyObject {
    func postItemViewController(_ vc: PostItemViewController, didPostItem item: LostItem)
}

// Shared data manager for lost items
class LostItemsManager {
    static let shared = LostItemsManager()
    
    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?
    private var fetchedItems: [LostItem] = []
    
    var allItems: [LostItem] {
        return fetchedItems
    }
    
    private init() {
        // Start listening to Firestore on initialization
        startListening()
    }
    
    deinit {
        listener?.remove()
    }
    
    func startListening() {
        print("👂 Starting Firestore listener for lost items...")
        
        listener = db.collection("lostItems")
            .order(by: "timestamp", descending: true)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("❌ Error fetching items: \(error.localizedDescription)")
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    print("⚠️ No documents found")
                    return
                }
                
                print("📦 Fetched \(documents.count) items from Firestore")
                
                self.fetchedItems = documents.compactMap { doc -> LostItem? in
                    let data = doc.data()
                    
                    guard let title = data["title"] as? String,
                          let description = data["description"] as? String,
                          let location = data["location"] as? String,
                          let date = data["date"] as? String else {
                        print("⚠️ Skipping document \(doc.documentID) - missing required fields")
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
                
                print("✅ Parsed \(self.fetchedItems.count) valid items")
                
                // Notify listeners that data has updated
                NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
            }
    }
    
    func addItem(_ item: LostItem) {
        // This is called when an item is posted
        // We don't need to manually add it since the Firestore listener will pick it up
        print("➕ Item posted, Firestore listener will update automatically")
    }
}

extension Notification.Name {
    static let lostItemsDidUpdate = Notification.Name("lostItemsDidUpdate")
}

