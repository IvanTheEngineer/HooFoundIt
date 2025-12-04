//
//  SceneDelegate.swift
//  HooFoundIt
//
//  Created by Shawn Malik on 9/17/25.
//

import UIKit
import FirebaseAuth

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
    window = UIWindow(windowScene: windowScene)
    // Match launch screen background to avoid flash of black during startup
    let brandBackground = UIColor(red: 0.1075529826, green: 0.1317990494, blue: 0.3214904323, alpha: 1)
    window?.backgroundColor = brandBackground
        
        // Create the tab bar controller
        let tabBarController = UITabBarController()
        
        // Create the view controllers
        let profileVC = ProfileViewController()
        let profileNav = UINavigationController(rootViewController: profileVC)
        profileNav.tabBarItem = UITabBarItem(title: "Profile", image: UIImage(systemName: "person.circle"), tag: 0)
        
        let postVC = PostItemViewController()
        let postNav = UINavigationController(rootViewController: postVC)
        postNav.tabBarItem = UITabBarItem(title: "Post", image: UIImage(systemName: "plus.circle"), tag: 1)
        
        let listVC = ListViewController()
        let listNav = UINavigationController(rootViewController: listVC)
        listNav.tabBarItem = UITabBarItem(title: "List", image: UIImage(systemName: "list.bullet"), tag: 2)
        
        let mapVC = MapViewController()
        let mapNav = UINavigationController(rootViewController: mapVC)
        mapNav.tabBarItem = UITabBarItem(title: "Map", image: UIImage(systemName: "map"), tag: 3)
        
        let claimsVC = ClaimsViewController()
        let claimsNav = UINavigationController(rootViewController: claimsVC)
        claimsNav.tabBarItem = UITabBarItem(title: "Claims", image: UIImage(systemName: "hand.raised"), tag: 4)
        
        // Configure tab bar appearance
        if #available(iOS 15.0, *) {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = .systemBackground
            tabBarController.tabBar.standardAppearance = appearance
            tabBarController.tabBar.scrollEdgeAppearance = appearance
        }
        
        // Ensure initial view matches launch screen for a seamless transition
        tabBarController.view.backgroundColor = brandBackground

        // Set view controllers - Order: Lost Items, Map, Post, Claims, Profile
        tabBarController.viewControllers = [listNav, mapNav, postNav, claimsNav, profileNav]
        
        // Set delegate after map is created
        postVC.delegate = mapVC
        mapVC.postDelegate = postVC // Give map a reference to post VC for button presentation
        
        window?.rootViewController = tabBarController
        window?.makeKeyAndVisible()
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        handleIncoming(url: url)
    }

    // Optional: keep this if you later switch to Universal Links
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        if let url = userActivity.webpageURL { handleIncoming(url: url) }
    }

    private func handleIncoming(url: URL) {
        // If it's our custom scheme, extract the original HTTPS magic link from ?link=
        if url.scheme == "hoofoundit" {
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let link = components.queryItems?.first(where: { $0.name == "link" })?.value {
                completeSignIn(with: link)
                return
            }
        }

        // If someday you enable Universal Links, this also works:
        completeSignIn(with: url.absoluteString)
    }

    private func completeSignIn(with link: String) {
        guard Auth.auth().isSignIn(withEmailLink: link) else { return }

        let cachedEmail = UserDefaults.standard.string(forKey: "EmailForSignIn") ?? ""
        let emailToUse = cachedEmail.isEmpty ? promptForEmailSync() : cachedEmail

        Auth.auth().signIn(withEmail: emailToUse, link: link) { [weak self] result, error in
            if let error = error { 
                print("Sign-in error: \(error.localizedDescription)")
                self?.presentAlert(title: "Sign-in failed", message: error.localizedDescription)
                return 
            }
            
            if let user = result?.user {
                print("User signed in: \(user.email ?? "unknown")")
                print("User ID: \(user.uid)")
                
                // Force token refresh immediately after sign-in
                user.getIDTokenForcingRefresh(true) { token, tokenError in
                    if let token = token {
                        print("Token refreshed after sign-in (length: \(token.count))")
                    } else if let tokenError = tokenError {
                        print("Token refresh failed: \(tokenError.localizedDescription)")
                    }
                }
            }
            
            if !cachedEmail.isEmpty { UserDefaults.standard.removeObject(forKey: "EmailForSignIn") }
            self?.presentAlert(title: "Signed in", message: "Welcome \(result?.user.email ?? emailToUse)!")
        }
    }

    // Simple blocking prompt; replace with a nicer flow if you prefer
    private func promptForEmailSync() -> String {
        var email = ""
        let sema = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            let alert = UIAlertController(title: "Confirm Email",
                                          message: "Enter the email used for the magic link.",
                                          preferredStyle: .alert)
            alert.addTextField { tf in
                tf.keyboardType = .emailAddress
                tf.autocapitalizationType = .none
            }
            alert.addAction(UIAlertAction(title: "Continue", style: .default, handler: { _ in
                email = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                sema.signal()
            }))
            self.topVC()?.present(alert, animated: true)
        }
        sema.wait()
        return email
    }

    private func presentAlert(title: String, message: String) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self.topVC()?.present(alert, animated: true)
        }
    }

    private func topVC(base: UIViewController? = nil) -> UIViewController? {
        let baseVC = base ?? window?.rootViewController
        if let nav = baseVC as? UINavigationController { return topVC(base: nav.visibleViewController) }
        if let tab = baseVC as? UITabBarController { return topVC(base: tab.selectedViewController) }
        if let presented = baseVC?.presentedViewController { return topVC(base: presented) }
        return baseVC
    }
}
