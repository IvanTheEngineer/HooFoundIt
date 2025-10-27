//
//  LostItem.swift
//  HooFoundIt
//
//  Simple model shared between map + post flows.
//

import Foundation

struct LostItem {
    let title: String
    let description: String
    let location: String   // human-readable location text
    let date: String       // "yyyy-MM-dd"
    
    var id: String { "\(title)-\(location)-\(date)" }
}

// This lets PostItemViewController tell whoever presented it
// "here's the item the user just submitted".
protocol PostItemViewControllerDelegate: AnyObject {
    func postItemViewController(_ vc: PostItemViewController, didPostItem item: LostItem)
}

// Shared data manager for lost items
class LostItemsManager {
    static let shared = LostItemsManager()
    
    private let dummyItems = [
        LostItem(title: "iPhone 15 Pro",
                 description: "Lost near Alderman Library. Black case with UVA sticker.",
                 location: "Alderman Library",
                 date: "2024-12-18"),
        LostItem(title: "MacBook Air",
                 description: "Silver MacBook Air with stickers on the back. Last seen in Clemons.",
                 location: "Clemons Library",
                 date: "2024-12-17"),
        LostItem(title: "AirPods Pro",
                 description: "White AirPods Pro in black case. Lost during basketball game.",
                 location: "Mem Gym",
                 date: "2024-12-16"),
        LostItem(title: "UVA Hoodie",
                 description: "Navy blue UVA hoodie with orange lettering. Size L.",
                 location: "Newcomb Hall",
                 date: "2024-12-15"),
        LostItem(title: "Water Bottle",
                 description: "Hydro Flask water bottle, navy blue with UVA logo.",
                 location: "Clark Hall",
                 date: "2024-12-14"),
        LostItem(title: "Textbook",
                 description: "Calculus textbook by Stewart. 8th edition.",
                 location: "Chemistry Building",
                 date: "2024-12-13"),
        LostItem(title: "Keys",
                 description: "Keychain with UVA lanyard and 3 keys. Car key fob included.",
                 location: "Rice Hall",
                 date: "2024-12-12"),
        LostItem(title: "Wallet",
                 description: "Brown leather wallet with student ID and credit cards.",
                 location: "Scott Stadium",
                 date: "2024-12-11")
    ]
    
    private var postedItems: [LostItem] = []
    
    var allItems: [LostItem] {
        dummyItems + postedItems
    }
    
    func addItem(_ item: LostItem) {
        print("➕ Manager: Adding item '\(item.title)' to posted items")
        postedItems.append(item)
        print("➕ Manager: Total items now: \(allItems.count)")
        NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
    }
    
    private init() {}
}

extension Notification.Name {
    static let lostItemsDidUpdate = Notification.Name("lostItemsDidUpdate")
}

