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
}

// This lets PostItemViewController tell whoever presented it
// "here's the item the user just submitted".
protocol PostItemViewControllerDelegate: AnyObject {
    func postItemViewController(_ vc: PostItemViewController, didPostItem item: LostItem)
}

