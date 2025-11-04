# Admin Management Guide

## Adding or Removing Admin Users

Admin emails must be updated in **3 locations**:

### 1. AdminConfig.swift
```swift
static let adminEmails: Set<String> = [
    "ivankisselev7@gmail.com",
    "newadmin@virginia.edu"  // Add new admins here
]
```

### 2. Firestore Rules (Firebase Console)
```javascript
function isAdmin() {
  return isAuthenticated() && 
         request.auth.token.email in [
           'ivankisselev7@gmail.com',
           'newadmin@virginia.edu'  // Add new admins here
         ];
}
```

### 3. Storage Rules (Firebase Console)
```javascript
function isAdmin() {
  return request.auth != null &&
         request.auth.token.email in [
           'ivankisselev7@gmail.com',
           'newadmin@virginia.edu'  // Add new admins here
         ];
}
```

## Why 3 Locations?

- **AdminConfig.swift**: Controls UI (shows "All Posts (Admin)", enables edit/delete buttons)
- **Firestore Rules**: Server-side security for database operations
- **Storage Rules**: Server-side security for image storage

All three must match to ensure both UI and security work correctly.

## Admin Privileges

Admins can:
- ✅ View ALL items from ALL users
- ✅ Edit ANY item
- ✅ Delete ANY item (including all images)
- ✅ View ALL claims
- ✅ Approve/Deny/Delete ANY claim

## Current Admins
- ivankisselev7@gmail.com
