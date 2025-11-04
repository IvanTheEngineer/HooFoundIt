//
//  AdminConfig.swift
//  HooFoundIt
//
//  Admin user configuration and privileges
//

import Foundation
import FirebaseAuth

struct AdminConfig {
    
    // MARK: - Admin Email List
    /// ⚠️ IMPORTANT: When adding/removing admins, update BOTH locations:
    /// 1. This file (AdminConfig.swift)
    /// 2. Firebase Console -> Firestore Rules (isAdmin function)
    /// 3. Firebase Console -> Storage Rules (isAdmin function)
    static let adminEmails: Set<String> = [
        "ivankisselev7@gmail.com"
    ]
    
    // MARK: - Admin Privilege Checks
    
    /// Check if a given email has admin privileges
    static func isAdmin(email: String?) -> Bool {
        guard let email = email?.lowercased() else { return false }
        return adminEmails.contains(email)
    }
    
    /// Check if the current authenticated user is an admin
    static func isCurrentUserAdmin() -> Bool {
        guard let email = FirebaseAuth.Auth.auth().currentUser?.email else {
            return false
        }
        return isAdmin(email: email)
    }
}
