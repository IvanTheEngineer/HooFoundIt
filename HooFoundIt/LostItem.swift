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
    let storedAtLocation: String   // human-readable location text (required)
    let foundAtLocation: String?   // human-readable location text (optional)
    let date: String       // "yyyy-MM-dd"
    let contact: String?
    let imageURLs: [String]? // Multiple image URLs
    let documentID: String?  // Firestore document ID
    let storedAtLatitude: Double?    // GPS latitude for stored location
    let storedAtLongitude: Double?   // GPS longitude for stored location
    let foundAtLatitude: Double?     // GPS latitude for found location (optional)
    let foundAtLongitude: Double?    // GPS longitude for found location (optional)
    let posterEmail: String? // Email of the person who posted
    let claimStatus: ClaimStatus // Status of claim
    let claimedBy: String? // Email of person who claimed it
    
    init(title: String, description: String, storedAtLocation: String, foundAtLocation: String? = nil, date: String, contact: String? = nil, imageURLs: [String]? = nil, documentID: String? = nil, storedAtLatitude: Double? = nil, storedAtLongitude: Double? = nil, foundAtLatitude: Double? = nil, foundAtLongitude: Double? = nil, posterEmail: String? = nil, claimStatus: ClaimStatus = .unclaimed, claimedBy: String? = nil) {
        self.title = title
        self.description = description
        self.storedAtLocation = storedAtLocation
        self.foundAtLocation = foundAtLocation
        self.date = date
        self.contact = contact
        self.imageURLs = imageURLs
        self.documentID = documentID
        self.storedAtLatitude = storedAtLatitude
        self.storedAtLongitude = storedAtLongitude
        self.foundAtLatitude = foundAtLatitude
        self.foundAtLongitude = foundAtLongitude
        self.posterEmail = posterEmail
        self.claimStatus = claimStatus
        self.claimedBy = claimedBy
    }
    
    var id: String { 
        if let docID = documentID {
            return docID
        }
        return "\(title)-\(storedAtLocation)-\(date)"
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
                          let storedAtLocation = data["storedAtLocation"] as? String,
                          let date = data["date"] as? String else {
                        print("⚠️ Skipping document \(doc.documentID) - missing required fields")
                        return nil
                    }
                    
                    let foundAtLocation = data["foundAtLocation"] as? String
                    let contact = data["contact"] as? String
                    let imageURLs = data["imageURLs"] as? [String]
                    let storedAtLatitude = data["storedAtLatitude"] as? Double
                    let storedAtLongitude = data["storedAtLongitude"] as? Double
                    let foundAtLatitude = data["foundAtLatitude"] as? Double
                    let foundAtLongitude = data["foundAtLongitude"] as? Double
                    let posterEmail = data["posterEmail"] as? String
                    let claimStatusString = data["claimStatus"] as? String ?? "Unclaimed"
                    let claimStatus = ClaimStatus(rawValue: claimStatusString) ?? .unclaimed
                    let claimedBy = data["claimedBy"] as? String
                    
                    return LostItem(
                        title: title,
                        description: description,
                        storedAtLocation: storedAtLocation,
                        foundAtLocation: foundAtLocation,
                        date: date,
                        contact: contact,
                        imageURLs: imageURLs,
                        documentID: doc.documentID,
                        storedAtLatitude: storedAtLatitude,
                        storedAtLongitude: storedAtLongitude,
                        foundAtLatitude: foundAtLatitude,
                        foundAtLongitude: foundAtLongitude,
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

