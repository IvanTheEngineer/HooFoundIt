//
//  AppDelegate.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseCore
import GoogleMaps
import GooglePlaces

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Initialize Firebase
        FirebaseApp.configure()

        // Single Google API Key for Maps, Places, and Gemini AI
        let googleAPIKey = "YOUR_GOOGLE_API_KEY_HERE"
        
        // Initialize Google Maps SDK
        GMSServices.provideAPIKey(googleAPIKey)
        
        // Initialize Google Places SDK
        GMSPlacesClient.provideAPIKey(googleAPIKey)
        
        // Initialize AI Assist Service with same API Key
        AIAssistService.shared.configure(apiKey: googleAPIKey)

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

