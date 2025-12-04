//
//  ClaimsViewController.swift
//  HooFoundIt
//
//  Manages incoming and outgoing claims
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

final class ClaimsViewController: UIViewController {
    
    private let searchBar = UISearchBar()
    private let segmentedControl = UISegmentedControl(items: ["Received", "Sent"])
    private let tableView = UITableView()
    private let emptyLabel = UILabel()
    
    private var incomingClaims: [ClaimRequest] = []
    private var outgoingClaims: [ClaimRequest] = []
    private var filteredIncomingClaims: [ClaimRequest] = []
    private var filteredOutgoingClaims: [ClaimRequest] = []
    
    private let db = Firestore.firestore()
    private var claimsListener: ListenerRegistration?
    private var currentUserEmail: String?
    private var authListener: AuthStateDidChangeListenerHandle?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Claims"
        view.backgroundColor = UIColor(red: 0.10755298256220258, green: 0.13179904939234063, blue: 0.32149043227687024, alpha: 1)
        
        // Set navigation bar title to white for blue background
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        appearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        
        setupUI()
        loadClaims()
        
        // Listen for Firebase auth changes
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            print("Auth state changed: \(user?.email ?? "signed out")")
            self?.loadClaims()
        }
    }
    
    deinit {
        claimsListener?.remove()
        if let authListener = authListener {
            Auth.auth().removeStateDidChangeListener(authListener)
        }
    }
    
    private func setupUI() {
        // Search bar
        searchBar.delegate = self
        searchBar.placeholder = "Search by item title or email"
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.searchBarStyle = .minimal
        searchBar.backgroundImage = UIImage()
        searchBar.returnKeyType = .done
        searchBar.enablesReturnKeyAutomatically = false
        view.addSubview(searchBar)
        
        // Tap gesture to dismiss keyboard
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        
        // Segmented control
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false
        segmentedControl.backgroundColor = .secondarySystemBackground
        segmentedControl.selectedSegmentTintColor = .systemOrange
        segmentedControl.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        segmentedControl.setTitleTextAttributes([.foregroundColor: UIColor.systemOrange], for: .normal)
        view.addSubview(segmentedControl)
        
        // Table view
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .clear
        tableView.register(ClaimCell.self, forCellReuseIdentifier: "ClaimCell")
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 120
        tableView.separatorStyle = .none
        tableView.keyboardDismissMode = .onDrag
        view.addSubview(tableView)
        
        // Empty state label
        emptyLabel.text = "No claims yet"
        emptyLabel.textColor = .systemGray
        emptyLabel.font = .systemFont(ofSize: 18, weight: .medium)
        emptyLabel.textAlignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true
        view.addSubview(emptyLabel)
        
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            
            segmentedControl.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 8),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            segmentedControl.heightAnchor.constraint(equalToConstant: 32),
            
            tableView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    @objc private func segmentChanged() {
        tableView.reloadData()
        updateEmptyState()
    }
    
    @objc private func dismissKeyboard() {
        searchBar.resignFirstResponder()
    }
    
    private func loadClaims() {
        // ALWAYS remove existing listener first to prevent stale auth issues
        claimsListener?.remove()
        claimsListener = nil
        
        guard let currentUser = Auth.auth().currentUser,
              let userEmail = currentUser.email else {
            print("No authenticated user found for claims")
            self.currentUserEmail = nil
            incomingClaims = []
            outgoingClaims = []
            filteredIncomingClaims = []
            filteredOutgoingClaims = []
            tableView.reloadData()
            updateEmptyState()
            return
        }
        
        // Store the current user email to validate listener callbacks
        self.currentUserEmail = userEmail
        
        print("Current user: \(userEmail)")
        print("User UID: \(currentUser.uid)")
        
        // Force refresh the token to ensure we have latest permissions
        currentUser.getIDTokenForcingRefresh(true) { token, error in
            if let error = error {
                print("Error refreshing token: \(error.localizedDescription)")
            } else if let token = token {
                print("Auth token refreshed (length: \(token.count))")
            }
        }
        
        // Listen for all claims related to this user
        print("Setting up claims listener for user: \(userEmail)")
        
        claimsListener = db.collection("claimRequests")
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                // CRITICAL: Check if user changed since listener was set up
                guard let listenerUserEmail = self.currentUserEmail,
                      listenerUserEmail == userEmail else {
                    print("Ignoring listener callback - user changed from \(userEmail) to \(self.currentUserEmail ?? "nil")")
                    return
                }
                
                if let error = error {
                    print("Error fetching claims: \(error.localizedDescription)")
                    
                    // Clear claims and update UI even on error
                    self.incomingClaims = []
                    self.outgoingClaims = []
                    self.tableView.reloadData()
                    self.updateEmptyState()
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    print("No claim documents found")
                    return
                }
                
                print("Found \(documents.count) claim documents")
                
                var incoming: [ClaimRequest] = []
                var outgoing: [ClaimRequest] = []
                
                for doc in documents {
                    let data = doc.data()
                    
                    guard let itemID = data["itemID"] as? String,
                          let itemTitle = data["itemTitle"] as? String,
                          let claimerEmail = data["claimerEmail"] as? String,
                          let posterEmail = data["posterEmail"] as? String,
                          let status = data["status"] as? String else {
                        continue
                    }
                    
                    // Handle timestamp - it might be null right after creation with serverTimestamp()
                    let timestamp: Date
                    if let firestoreTimestamp = data["timestamp"] as? Timestamp {
                        timestamp = firestoreTimestamp.dateValue()
                    } else {
                        // Fallback to current date if timestamp not yet set
                        timestamp = Date()
                    }
                    
                    let claim = ClaimRequest(
                        id: doc.documentID,
                        itemID: itemID,
                        itemTitle: itemTitle,
                        claimerEmail: claimerEmail,
                        posterEmail: posterEmail,
                        status: status,
                        timestamp: timestamp
                    )
                    
                    // Incoming: claims on items I posted (someone else wants my item)
                    if posterEmail == listenerUserEmail && claimerEmail != listenerUserEmail {
                        incoming.append(claim)
                    }
                    // Outgoing: claims I made (I want someone else's item)
                    else if claimerEmail == listenerUserEmail && posterEmail != listenerUserEmail {
                        outgoing.append(claim)
                    }
                }
                
                print("Total: \(incoming.count) incoming, \(outgoing.count) outgoing claims for \(listenerUserEmail)")
                
                self.incomingClaims = incoming.sorted { $0.timestamp > $1.timestamp }
                self.outgoingClaims = outgoing.sorted { $0.timestamp > $1.timestamp }
                
                // Apply current search filter
                self.applySearchFilter()
            }
    }
    
    private func applySearchFilter() {
        let searchText = searchBar.text?.lowercased() ?? ""
        
        if searchText.isEmpty {
            filteredIncomingClaims = incomingClaims
            filteredOutgoingClaims = outgoingClaims
        } else {
            filteredIncomingClaims = incomingClaims.filter { claim in
                claim.itemTitle.lowercased().contains(searchText) ||
                claim.claimerEmail.lowercased().contains(searchText) ||
                claim.posterEmail.lowercased().contains(searchText)
            }
            
            filteredOutgoingClaims = outgoingClaims.filter { claim in
                claim.itemTitle.lowercased().contains(searchText) ||
                claim.claimerEmail.lowercased().contains(searchText) ||
                claim.posterEmail.lowercased().contains(searchText)
            }
        }
        
        tableView.reloadData()
        updateEmptyState()
    }
    
    private func updateEmptyState() {
        let isEmpty = segmentedControl.selectedSegmentIndex == 0 
            ? filteredIncomingClaims.isEmpty 
            : filteredOutgoingClaims.isEmpty
        
        if isEmpty && !(searchBar.text?.isEmpty ?? true) {
            emptyLabel.text = "No claims match your search"
        } else {
            emptyLabel.text = "No claims yet"
        }
        
        emptyLabel.isHidden = !isEmpty
    }
    
    private func approveClaim(_ claim: ClaimRequest) {
        let alert = UIAlertController(
            title: "Approve Claim",
            message: "Approve claim from \(claim.claimerEmail)?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Approve", style: .default) { [weak self] _ in
            self?.processClaim(claim, approved: true)
        })
        
        present(alert, animated: true)
    }
    
    private func denyClaim(_ claim: ClaimRequest) {
        let alert = UIAlertController(
            title: "Deny Claim",
            message: "Deny claim from \(claim.claimerEmail)?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Deny", style: .destructive) { [weak self] _ in
            self?.processClaim(claim, approved: false)
        })
        
        present(alert, animated: true)
    }
    
    private func processClaim(_ claim: ClaimRequest, approved: Bool) {
        if approved {
            // When approving, deny all other pending claims for this item
            denyAllOtherClaims(for: claim)
        } else {
            // Just deny this one claim
            let batch = db.batch()
            let claimRef = db.collection("claimRequests").document(claim.id)
            batch.updateData(["status": "denied"], forDocument: claimRef)
            
            batch.commit { [weak self] error in
                guard let self = self else { return }
                
                if let error = error {
                    print("Error denying claim: \(error.localizedDescription)")
                    self.showAlert(title: "Error", message: "Failed to deny claim. Please try again.")
                } else {
                    print("Claim denied successfully")
                    // Check if there are other pending/approved claims
                    self.checkAndResetItemStatus(for: claim.itemID)
                }
            }
        }
    }
    
    private func denyAllOtherClaims(for approvedClaim: ClaimRequest) {
        // First, fetch all claims for this item
        db.collection("claimRequests")
            .whereField("itemID", isEqualTo: approvedClaim.itemID)
            .getDocuments { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("Error fetching claims: \(error.localizedDescription)")
                    self.showAlert(title: "Error", message: "Failed to process claim. Please try again.")
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    print("No claims found")
                    return
                }
                
                let batch = self.db.batch()
                
                // Process each claim
                for doc in documents {
                    let claimRef = doc.reference
                    if doc.documentID == approvedClaim.id {
                        // This is the approved claim
                        batch.updateData(["status": "approved"], forDocument: claimRef)
                    } else {
                        // All other claims get denied
                        let status = doc.data()["status"] as? String
                        if status == "pending" {
                            batch.updateData(["status": "denied"], forDocument: claimRef)
                            print("Denying other claim: \(doc.documentID)")
                        }
                    }
                }
                
                // Update the item status to claimed
                let itemRef = self.db.collection("lostItems").document(approvedClaim.itemID)
                batch.updateData([
                    "claimStatus": ClaimStatus.claimed.rawValue,
                    "claimedBy": approvedClaim.claimerEmail
                ], forDocument: itemRef)
                
                batch.commit { error in
                    if let error = error {
                        print("Error processing claims: \(error.localizedDescription)")
                        self.showAlert(title: "Error", message: "Failed to process claim. Please try again.")
                    } else {
                        print("Claim approved and other claims denied successfully")
                        NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
                    }
                }
            }
    }
    
    private func checkAndResetItemStatus(for itemID: String) {
        // Check if there are any other pending or approved claims for this item
        db.collection("claimRequests")
            .whereField("itemID", isEqualTo: itemID)
            .whereField("status", in: ["pending", "approved"])
            .getDocuments { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("Error checking other claims: \(error.localizedDescription)")
                    return
                }
                
                // If no other pending/approved claims exist, reset item status to unclaimed
                if snapshot?.documents.isEmpty ?? true {
                    let itemRef = self.db.collection("lostItems").document(itemID)
                    itemRef.updateData([
                        "claimStatus": ClaimStatus.unclaimed.rawValue,
                        "claimedBy": FieldValue.delete()
                    ]) { error in
                        if let error = error {
                            print("Error resetting item status: \(error.localizedDescription)")
                        } else {
                            print("Item status reset to unclaimed")
                            NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
                        }
                    }
                } else {
                    print("Other claims exist, keeping item status")
                    NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
                }
            }
    }
    
    private func cancelClaim(_ claim: ClaimRequest) {
        let alert = UIAlertController(
            title: "Cancel Claim",
            message: "Cancel your claim for \(claim.itemTitle)?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "No", style: .cancel))
        alert.addAction(UIAlertAction(title: "Cancel Claim", style: .destructive) { [weak self] _ in
            self?.deleteClaim(claim)
        })
        
        present(alert, animated: true)
    }
    
    private func deleteClaim(_ claim: ClaimRequest) {
        let claimRef = db.collection("claimRequests").document(claim.id)
        
        claimRef.delete { [weak self] error in
            guard let self = self else { return }
            
            if let error = error {
                print("Error deleting claim: \(error.localizedDescription)")
                self.showAlert(title: "Error", message: "Failed to cancel claim. Please try again.")
                return
            }
            
            print("Claim deleted successfully")
            
            // Check if there are other claims and reset item status if needed
            self.checkAndResetItemStatus(for: claim.itemID)
        }
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource
extension ClaimsViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return segmentedControl.selectedSegmentIndex == 0 ? filteredIncomingClaims.count : filteredOutgoingClaims.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ClaimCell", for: indexPath) as! ClaimCell
        let claim = segmentedControl.selectedSegmentIndex == 0 
            ? filteredIncomingClaims[indexPath.row] 
            : filteredOutgoingClaims[indexPath.row]
        
        let isIncoming = segmentedControl.selectedSegmentIndex == 0
        cell.configure(with: claim, isIncoming: isIncoming)
        cell.onApprove = { [weak self] in
            self?.approveClaim(claim)
        }
        cell.onDeny = { [weak self] in
            self?.denyClaim(claim)
        }
        cell.onCancel = { [weak self] in
            self?.cancelClaim(claim)
        }
        cell.onViewDetails = { [weak self] in
            self?.viewItemDetails(claim)
        }
        
        return cell
    }
}

// MARK: - UITableViewDelegate
extension ClaimsViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
    }
    
    private func viewItemDetails(_ claim: ClaimRequest) {
        // Fetch the full item details
        db.collection("lostItems").document(claim.itemID).getDocument { [weak self] snapshot, error in
            guard let self = self else { return }
            
            if let error = error {
                print("Error fetching item: \(error.localizedDescription)")
                self.showAlert(title: "Error", message: "Failed to load item details.")
                return
            }
            
            guard let data = snapshot?.data(),
                  let title = data["title"] as? String,
                  let description = data["description"] as? String,
                  let storedAtLocation = data["storedAtLocation"] as? String,
                  let date = data["date"] as? String else {
                print("Error: Missing required fields")
                self.showAlert(title: "Error", message: "Failed to load item details.")
                return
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
            
            let item = LostItem(
                title: title,
                description: description,
                storedAtLocation: storedAtLocation,
                foundAtLocation: foundAtLocation,
                date: date,
                contact: contact,
                imageURLs: imageURLs,
                documentID: claim.itemID,
                storedAtLatitude: storedAtLatitude,
                storedAtLongitude: storedAtLongitude,
                foundAtLatitude: foundAtLatitude,
                foundAtLongitude: foundAtLongitude,
                posterEmail: posterEmail,
                claimStatus: claimStatus,
                claimedBy: claimedBy
            )
            
            let detailVC = ItemDetailViewController(item: item)
            self.navigationController?.pushViewController(detailVC, animated: true)
        }
    }
}

// MARK: - Custom Claim Cell
final class ClaimCell: UITableViewCell {
    private let containerView = UIView()
    private let titleLabel = UILabel()
    private let emailLabel = UILabel()
    private let statusLabel = UILabel()
    private let dateLabel = UILabel()
    private let viewDetailsButton = UIButton(type: .system)
    private let approveButton = UIButton(type: .system)
    private let denyButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let buttonsStackView = UIStackView()
    
    private var buttonsBottomConstraint: NSLayoutConstraint!
    private var viewDetailsBottomConstraint: NSLayoutConstraint!
    
    var onApprove: (() -> Void)?
    var onDeny: (() -> Void)?
    var onCancel: (() -> Void)?
    var onViewDetails: (() -> Void)?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        backgroundColor = .clear
        selectionStyle = .none
        
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.backgroundColor = .systemBackground
        containerView.layer.cornerRadius = 12
        containerView.layer.borderWidth = 1
        containerView.layer.borderColor = UIColor.systemGray5.cgColor
        contentView.addSubview(containerView)
        
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 2
        
        emailLabel.font = .systemFont(ofSize: 15)
        emailLabel.textColor = .systemOrange
        
        statusLabel.font = .systemFont(ofSize: 14, weight: .medium)
        statusLabel.textColor = .systemGray
        
        dateLabel.font = .systemFont(ofSize: 14)
        dateLabel.textColor = .secondaryLabel
        
        // View Details button
        viewDetailsButton.setTitle("View Details →", for: .normal)
        viewDetailsButton.setTitleColor(.systemBlue, for: .normal)
        viewDetailsButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        viewDetailsButton.addTarget(self, action: #selector(viewDetailsTapped), for: .touchUpInside)
        
        // Action buttons
        approveButton.setTitle("✓ Approve", for: .normal)
        approveButton.backgroundColor = .systemGreen
        approveButton.setTitleColor(.white, for: .normal)
        approveButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        approveButton.layer.cornerRadius = 8
        approveButton.addTarget(self, action: #selector(approveTapped), for: .touchUpInside)
        
        denyButton.setTitle("✕ Deny", for: .normal)
        denyButton.backgroundColor = .systemRed
        denyButton.setTitleColor(.white, for: .normal)
        denyButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        denyButton.layer.cornerRadius = 8
        denyButton.addTarget(self, action: #selector(denyTapped), for: .touchUpInside)
        
        cancelButton.setTitle("Cancel Claim", for: .normal)
        cancelButton.backgroundColor = .systemRed
        cancelButton.setTitleColor(.white, for: .normal)
        cancelButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cancelButton.layer.cornerRadius = 8
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        
        buttonsStackView.axis = .horizontal
        buttonsStackView.spacing = 12
        buttonsStackView.distribution = .fillEqually
        
        [titleLabel, emailLabel, statusLabel, dateLabel, viewDetailsButton, buttonsStackView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            emailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            emailLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            emailLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            statusLabel.topAnchor.constraint(equalTo: emailLabel.bottomAnchor, constant: 6),
            statusLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            
            dateLabel.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            dateLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            viewDetailsButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            viewDetailsButton.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            viewDetailsButton.heightAnchor.constraint(equalToConstant: 32),
            
            buttonsStackView.topAnchor.constraint(equalTo: viewDetailsButton.bottomAnchor, constant: 8),
            buttonsStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            buttonsStackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            buttonsStackView.heightAnchor.constraint(equalToConstant: 40)
        ])
        
        // Create alternative bottom constraints
        buttonsBottomConstraint = buttonsStackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -12)
        viewDetailsBottomConstraint = viewDetailsButton.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -12)
    }
    
    func configure(with claim: ClaimRequest, isIncoming: Bool) {
        titleLabel.text = claim.itemTitle
        
        if isIncoming {
            emailLabel.text = "👤 From: \(claim.claimerEmail)"
        } else {
            emailLabel.text = "📧 Your claim on item posted by: \(claim.posterEmail)"
        }
        
        // Status
        switch claim.status {
        case "pending":
            statusLabel.text = "⏱ Pending"
            statusLabel.textColor = .systemYellow
        case "approved":
            statusLabel.text = "✅ Approved"
            statusLabel.textColor = .systemGreen
        case "denied":
            statusLabel.text = "❌ Denied"
            statusLabel.textColor = .systemRed
        default:
            statusLabel.text = claim.status
            statusLabel.textColor = .systemGray
        }
        
        // Date
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        dateLabel.text = formatter.string(from: claim.timestamp)
        
        // Clear previous buttons
        buttonsStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        // Configure buttons based on incoming/outgoing and status
        let shouldShowButtons: Bool
        
        if isIncoming && claim.status == "pending" {
            // Incoming pending: show Approve and Deny buttons
            buttonsStackView.addArrangedSubview(approveButton)
            buttonsStackView.addArrangedSubview(denyButton)
            shouldShowButtons = true
        } else if !isIncoming && claim.status == "pending" {
            // Outgoing pending: show Cancel button
            buttonsStackView.addArrangedSubview(cancelButton)
            shouldShowButtons = true
        } else {
            // Approved or Denied: no action buttons
            shouldShowButtons = false
        }
        
        // Update constraints based on whether buttons are shown
        buttonsStackView.isHidden = !shouldShowButtons
        buttonsBottomConstraint.isActive = shouldShowButtons
        viewDetailsBottomConstraint.isActive = !shouldShowButtons
    }
    
    @objc private func approveTapped() {
        onApprove?()
    }
    
    @objc private func denyTapped() {
        onDeny?()
    }
    
    @objc private func cancelTapped() {
        onCancel?()
    }
    
    @objc private func viewDetailsTapped() {
        onViewDetails?()
    }
}

// MARK: - UISearchBarDelegate
extension ClaimsViewController: UISearchBarDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        applySearchFilter()
    }
    
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
    
    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        searchBar.showsCancelButton = true
    }
    
    func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
        searchBar.showsCancelButton = false
    }
    
    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        searchBar.text = ""
        searchBar.resignFirstResponder()
        applySearchFilter()
    }
}
