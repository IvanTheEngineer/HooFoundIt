//
//  LostItem.swift
//  HooFoundIt
//
//  Simple model shared between map + post flows.
//

import Foundation
import FirebaseFirestore

enum ClaimStatus: String {
    case unclaimed = "Unclaimed"
    case pending = "Pending"
    case claimed = "Claimed"
}

struct LostItem {
    let title: String
    let description: String
    let location: String   // human-readable location text
    let date: String       // "yyyy-MM-dd"
    let contact: String?
    let imageURLs: [String]? // Multiple image URLs
    let documentID: String?  // Firestore document ID
    let latitude: Double?    // GPS latitude
    let longitude: Double?   // GPS longitude
    let posterEmail: String? // Email of the person who posted
    let claimStatus: ClaimStatus // Status of claim
    let claimedBy: String? // Email of person who claimed it
    
    init(title: String, description: String, location: String, date: String, contact: String? = nil, imageURLs: [String]? = nil, documentID: String? = nil, latitude: Double? = nil, longitude: Double? = nil, posterEmail: String? = nil, claimStatus: ClaimStatus = .unclaimed, claimedBy: String? = nil) {
        self.title = title
        self.description = description
        self.location = location
        self.date = date
        self.contact = contact
        self.imageURLs = imageURLs
        self.documentID = documentID
        self.latitude = latitude
        self.longitude = longitude
        self.posterEmail = posterEmail
        self.claimStatus = claimStatus
        self.claimedBy = claimedBy
    }
    
    var id: String { 
        if let docID = documentID {
            return docID
        }
        return "\(title)-\(location)-\(date)"
    }
    
    var isVerifiedUVA: Bool {
        guard let email = posterEmail?.lowercased() else { return false }
        return email.hasSuffix("@virginia.edu")
    }
    
    // Get all image URLs
    var allImageURLs: [String] {
        return imageURLs ?? []
    }
    
    // Get the first image URL for preview
    var previewImageURL: String? {
        return imageURLs?.first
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
                    let imageURLs = data["imageURLs"] as? [String]
                    let latitude = data["latitude"] as? Double
                    let longitude = data["longitude"] as? Double
                    let posterEmail = data["posterEmail"] as? String
                    let claimStatusString = data["claimStatus"] as? String ?? "Unclaimed"
                    let claimStatus = ClaimStatus(rawValue: claimStatusString) ?? .unclaimed
                    let claimedBy = data["claimedBy"] as? String
                    
                    return LostItem(
                        title: title,
                        description: description,
                        location: location,
                        date: date,
                        contact: contact,
                        imageURLs: imageURLs,
                        documentID: doc.documentID,
                        latitude: latitude,
                        longitude: longitude,
                        posterEmail: posterEmail,
                        claimStatus: claimStatus,
                        claimedBy: claimedBy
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

// Claim Request Model
struct ClaimRequest {
    let id: String
    let itemID: String
    let itemTitle: String
    let claimerEmail: String
    let posterEmail: String
    let status: String // "pending", "approved", "denied"
    let timestamp: Date
    
    init(id: String, itemID: String, itemTitle: String, claimerEmail: String, posterEmail: String, status: String, timestamp: Date) {
        self.id = id
        self.itemID = itemID
        self.itemTitle = itemTitle
        self.claimerEmail = claimerEmail
        self.posterEmail = posterEmail
        self.status = status
        self.timestamp = timestamp
    }
}

extension Notification.Name {
    static let lostItemsDidUpdate = Notification.Name("lostItemsDidUpdate")
    static let claimRequestsDidUpdate = Notification.Name("claimRequestsDidUpdate")
}

