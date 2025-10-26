//
//  AppDelegate.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseCore
import GoogleMaps     // ✅ make sure this import is here

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Initialize Firebase
        FirebaseApp.configure()

        // Initialize Google Maps SDK
        GMSServices.provideAPIKey("YOUR_GOOGLE_API_KEY_HERE")

        // If you plan to use the Places SDK too, you can reuse the same key:
        // GMSPlacesClient.provideAPIKey("YOUR_GOOGLE_MAPS_API_KEY_HERE")

        return true
    }

    // MARK: UISceneSession Lifecycle
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication,
                     didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Nothing needed here for now
    }
}

