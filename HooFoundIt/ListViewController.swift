//
//  ListViewController.swift
//  HooFoundIt
//

import UIKit
import FirebaseAuth
import FirebaseFirestore
import CoreLocation

final class ListViewController: UIViewController {

    private let tableView = UITableView()
    private let searchBar = UISearchBar()
    private var allItems: [LostItem] = []
    private var filteredItems: [LostItem] = []
    private let refreshControl = UIRefreshControl()
    
    // Location for distance filtering
    private let locationManager = CLLocationManager()
    private var currentUserLocation: CLLocation?
    
    private enum SortOption {
        case dateNewest
        case dateOldest
        case titleAZ
        case titleZA
    }
    
    private var currentSort: SortOption = .dateNewest

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Lost Items"
        view.backgroundColor = .systemBackground
        
        setupLocationManager()
        setupSearchBar()
        setupTableView()
        setupNavigationBar()
        loadItems()
        
        // Listen for updates
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(itemsDidUpdate),
            name: .lostItemsDidUpdate,
            object: nil
        )
    }
    
    private func setupLocationManager() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func itemsDidUpdate() {
        DispatchQueue.main.async {
            self.loadItems()
        }
    }
    
    private func setupNavigationBar() {
        // Sort button
        let sortButton = UIBarButtonItem(
            image: UIImage(systemName: "arrow.up.arrow.down"),
            style: .plain,
            target: self,
            action: #selector(showSortOptions)
        )
        
        // Filter button
        let filterButton = UIBarButtonItem(
            image: UIImage(systemName: "line.3.horizontal.decrease.circle"),
            style: .plain,
            target: self,
            action: #selector(showFilterOptions)
        )
        
        navigationItem.rightBarButtonItems = [sortButton, filterButton]
    }
    
    private func setupSearchBar() {
        searchBar.placeholder = "Search items..."
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.searchBarStyle = .minimal
        searchBar.returnKeyType = .done
        searchBar.enablesReturnKeyAutomatically = false  // Allow done key even when empty
        view.addSubview(searchBar)
        
        // Tap gesture to dismiss keyboard
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }
    
    @objc private func dismissKeyboard() {
        searchBar.resignFirstResponder()
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 120
        tableView.register(LostItemCell.self, forCellReuseIdentifier: "LostItemCell")
        tableView.keyboardDismissMode = .onDrag  // Dismiss keyboard when scrolling
        view.addSubview(tableView)
        
        // Add refresh control
        refreshControl.addTarget(self, action: #selector(refreshItems), for: .valueChanged)
        tableView.refreshControl = refreshControl
        
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            
            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
    
    private func loadItems() {
        allItems = LostItemsManager.shared.allItems
        applySortAndFilter()
        refreshControl.endRefreshing()
    }
    
    private func applySortAndFilter() {
        filteredItems = allItems
        
        // Apply search filter if there's text in search bar
        if let searchText = searchBar.text, !searchText.isEmpty {
            filteredItems = filteredItems.filter { item in
                item.title.localizedCaseInsensitiveContains(searchText) ||
                item.description.localizedCaseInsensitiveContains(searchText) ||
                item.storedAtLocation.localizedCaseInsensitiveContains(searchText) ||
                (item.foundAtLocation?.localizedCaseInsensitiveContains(searchText) ?? false)
            }
        }
        
        // Apply sort
        sortItems()
        
        tableView.reloadData()
    }
    
    private func sortItems() {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        switch currentSort {
        case .dateNewest:
            filteredItems.sort { item1, item2 in
                guard let date1 = dateFormatter.date(from: item1.date),
                      let date2 = dateFormatter.date(from: item2.date) else {
                    return false
                }
                return date1 > date2
            }
        case .dateOldest:
            filteredItems.sort { item1, item2 in
                guard let date1 = dateFormatter.date(from: item1.date),
                      let date2 = dateFormatter.date(from: item2.date) else {
                    return false
                }
                return date1 < date2
            }
        case .titleAZ:
            filteredItems.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .titleZA:
            filteredItems.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending }
        }
    }
    
    @objc private func showSortOptions() {
        let alert = UIAlertController(title: "Sort By", message: nil, preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Date (Newest First)", style: .default) { [weak self] _ in
            self?.currentSort = .dateNewest
            self?.applySortAndFilter()
        })
        
        alert.addAction(UIAlertAction(title: "Date (Oldest First)", style: .default) { [weak self] _ in
            self?.currentSort = .dateOldest
            self?.applySortAndFilter()
        })
        
        alert.addAction(UIAlertAction(title: "Title (A-Z)", style: .default) { [weak self] _ in
            self?.currentSort = .titleAZ
            self?.applySortAndFilter()
        })
        
        alert.addAction(UIAlertAction(title: "Title (Z-A)", style: .default) { [weak self] _ in
            self?.currentSort = .titleZA
            self?.applySortAndFilter()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.first
        }
        
        present(alert, animated: true)
    }
    
    @objc private func showFilterOptions() {
        let alert = UIAlertController(title: "Filter Items", message: "Choose a filter", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Show All", style: .default) { [weak self] _ in
            self?.applyFilter(nil)
        })
        
        // Time submenu
        alert.addAction(UIAlertAction(title: "Time", style: .default) { [weak self] _ in
            self?.showTimeFilterOptions()
        })
        
        // Location submenu
        alert.addAction(UIAlertAction(title: "Location", style: .default) { [weak self] _ in
            self?.showLocationFilterOptions()
        })
        
        // Status submenu
        alert.addAction(UIAlertAction(title: "Status", style: .default) { [weak self] _ in
            self?.showStatusFilterOptions()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.last
        }
        
        present(alert, animated: true)
    }
    
    private func showTimeFilterOptions() {
        let alert = UIAlertController(title: "Filter by Time", message: "Choose time period", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Today", style: .default) { [weak self] _ in
            self?.applyFilter(.today)
        })
        
        alert.addAction(UIAlertAction(title: "This Week", style: .default) { [weak self] _ in
            self?.applyFilter(.thisWeek)
        })
        
        alert.addAction(UIAlertAction(title: "This Month", style: .default) { [weak self] _ in
            self?.applyFilter(.thisMonth)
        })
        
        alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in
            self?.showFilterOptions()
        })
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.last
        }
        
        present(alert, animated: true)
    }
    
    private func showStatusFilterOptions() {
        let alert = UIAlertController(title: "Filter by Status", message: "Choose claim status", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Unclaimed", style: .default) { [weak self] _ in
            self?.applyFilter(.unclaimed)
        })
        
        alert.addAction(UIAlertAction(title: "Pending", style: .default) { [weak self] _ in
            self?.applyFilter(.pending)
        })
        
        alert.addAction(UIAlertAction(title: "Claimed", style: .default) { [weak self] _ in
            self?.applyFilter(.claimed)
        })
        
        alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in
            self?.showFilterOptions()
        })
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.last
        }
        
        present(alert, animated: true)
    }
    
    private func showLocationFilterOptions() {
        guard currentUserLocation != nil else {
            let alert = UIAlertController(
                title: "Location Required",
                message: "Please enable location services to use location-based filtering.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        let alert = UIAlertController(title: "Filter by Distance", message: "Choose maximum distance", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Within 1000 ft", style: .default) { [weak self] _ in
            self?.applyFilter(.within1000Feet)
        })
        
        alert.addAction(UIAlertAction(title: "Within 1 mile", style: .default) { [weak self] _ in
            self?.applyFilter(.within1Mile)
        })
        
        alert.addAction(UIAlertAction(title: "Within 5 miles", style: .default) { [weak self] _ in
            self?.applyFilter(.within5Miles)
        })
        
        alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in
            self?.showFilterOptions()
        })
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.last
        }
        
        present(alert, animated: true)
    }
    
    private enum FilterType {
        case today
        case thisWeek
        case thisMonth
        case within1000Feet
        case within1Mile
        case within5Miles
        case unclaimed
        case pending
        case claimed
    }
    
    private func applyFilter(_ filter: FilterType?) {
        guard let filter = filter else {
            applySortAndFilter()
            return
        }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let now = Date()
        
        allItems = LostItemsManager.shared.allItems.filter { item in
            switch filter {
            case .today:
                guard let itemDate = dateFormatter.date(from: item.date) else { return false }
                return Calendar.current.isDateInToday(itemDate)
                
            case .thisWeek:
                guard let itemDate = dateFormatter.date(from: item.date) else { return false }
                let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: now)!
                return itemDate >= weekAgo
                
            case .thisMonth:
                guard let itemDate = dateFormatter.date(from: item.date) else { return false }
                let monthAgo = Calendar.current.date(byAdding: .month, value: -1, to: now)!
                return itemDate >= monthAgo
                
            case .within1000Feet:
                return self.isItemWithinDistance(item, maxDistance: 304.8) // 1000 ft in meters
                
            case .within1Mile:
                return self.isItemWithinDistance(item, maxDistance: 1609.34) // 1 mile in meters
                
            case .within5Miles:
                return self.isItemWithinDistance(item, maxDistance: 8046.72) // 5 miles in meters
                
            case .unclaimed:
                return item.claimStatus == .unclaimed
                
            case .pending:
                return item.claimStatus == .pending
                
            case .claimed:
                return item.claimStatus == .claimed
            }
        }
        
        applySortAndFilter()
    }
    
    private func isItemWithinDistance(_ item: LostItem, maxDistance: Double) -> Bool {
        guard let userLocation = currentUserLocation else { return false }
        
        // Check stored location first
        if let lat = item.storedAtLatitude, let lon = item.storedAtLongitude {
            let itemLocation = CLLocation(latitude: lat, longitude: lon)
            let distance = userLocation.distance(from: itemLocation)
            if distance <= maxDistance {
                return true
            }
        }
        
        // Also check found location if it exists
        if let lat = item.foundAtLatitude, let lon = item.foundAtLongitude {
            let itemLocation = CLLocation(latitude: lat, longitude: lon)
            let distance = userLocation.distance(from: itemLocation)
            if distance <= maxDistance {
                return true
            }
        }
        
        return false
    }
    
    @objc private func refreshItems() {
        // The Firestore listener will automatically update,
        // but we can manually trigger a refresh of the UI
        print("Manual refresh triggered")
        loadItems()
    }
}

// MARK: - UISearchBarDelegate
extension ListViewController: UISearchBarDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        applySortAndFilter()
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
    }
}

// MARK: - UITableViewDataSource
extension ListViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredItems.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "LostItemCell", for: indexPath) as! LostItemCell
        cell.configure(with: filteredItems[indexPath.row])
        return cell
    }
}

// MARK: - UITableViewDelegate
extension ListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = filteredItems[indexPath.row]
        showItemDetail(item)
    }
    
    private func showItemDetail(_ item: LostItem) {
        let detailVC = ItemDetailViewController(item: item)
        navigationController?.pushViewController(detailVC, animated: true)
    }
    
    private func submitClaim(for item: LostItem) {
        guard let currentUserEmail = Auth.auth().currentUser?.email,
              let posterEmail = item.posterEmail,
              let itemID = item.documentID else {
            showAlert(title: "Error", message: "Unable to submit claim. Please try again.")
            return
        }
        
        let db = Firestore.firestore()
        
        // Create claim request
        let claimData: [String: Any] = [
            "itemID": itemID,
            "itemTitle": item.title,
            "claimerEmail": currentUserEmail,
            "posterEmail": posterEmail,
            "status": "pending",
            "timestamp": FieldValue.serverTimestamp()
        ]
        
        db.collection("claimRequests").addDocument(data: claimData) { [weak self] error in
            if let error = error {
                print("Error submitting claim: \(error.localizedDescription)")
                self?.showAlert(title: "Error", message: "Failed to submit claim. Please try again.")
                return
            }
            
            // Update item status to pending
            db.collection("lostItems").document(itemID).updateData([
                "claimStatus": ClaimStatus.pending.rawValue
            ]) { error in
                if let error = error {
                    print("Error updating item status: \(error.localizedDescription)")
                }
                
                print("Claim submitted successfully")
                self?.showAlert(title: "Success", message: "Your claim has been submitted!")
                
                // Refresh items
                NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
            }
        }
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - Custom Cell
final class LostItemCell: UITableViewCell {
    private let titleLabel = UILabel()
    private let verifiedBadge = UIButton(type: .system)
    private let storedLocationLabel = UILabel()
    private let foundLocationLabel = UILabel()
    private let dateLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let statusLabel = UILabel()
    private let containerView = UIView()
    private let itemImageView = UIImageView()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private var currentImageURL: String?  // Track current URL to prevent wrong image
    
    override func prepareForReuse() {
        super.prepareForReuse()
        // Clear image and URL to prevent showing stale image from previous cell
        itemImageView.image = nil
        itemImageView.isHidden = true
        currentImageURL = nil
    }
    
    private func setupUI() {
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.backgroundColor = .secondarySystemBackground
        containerView.layer.cornerRadius = 12
        contentView.addSubview(containerView)
        
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        // Allow title to compress/truncate to make room for badge
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        
        verifiedBadge.setTitle("✓ UVA", for: .normal)
        verifiedBadge.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        verifiedBadge.setTitleColor(.systemBlue, for: .normal)
        verifiedBadge.backgroundColor = .systemBlue.withAlphaComponent(0.15)
        verifiedBadge.layer.cornerRadius = 10
        verifiedBadge.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        // Badge should never compress - always show fully
        verifiedBadge.setContentHuggingPriority(.required, for: .horizontal)
        verifiedBadge.setContentCompressionResistancePriority(.required, for: .horizontal)
        verifiedBadge.isHidden = true
        verifiedBadge.addTarget(self, action: #selector(verifiedBadgeTapped), for: .touchUpInside)
        
        storedLocationLabel.font = .systemFont(ofSize: 14, weight: .medium)
        storedLocationLabel.textColor = .systemOrange
        storedLocationLabel.numberOfLines = 1
        storedLocationLabel.lineBreakMode = .byTruncatingTail
        
        foundLocationLabel.font = .systemFont(ofSize: 14, weight: .medium)
        foundLocationLabel.textColor = .systemOrange
        foundLocationLabel.numberOfLines = 1
        foundLocationLabel.lineBreakMode = .byTruncatingTail
        foundLocationLabel.isHidden = true
        
        dateLabel.font = .systemFont(ofSize: 14)
        dateLabel.textColor = .secondaryLabel
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        
        statusLabel.font = .systemFont(ofSize: 14, weight: .medium)
        statusLabel.textColor = .systemGray
        
        descriptionLabel.font = .systemFont(ofSize: 15)
        descriptionLabel.textColor = .secondaryLabel
        descriptionLabel.numberOfLines = 2
        
        itemImageView.contentMode = .scaleAspectFill
        itemImageView.clipsToBounds = true
        itemImageView.layer.cornerRadius = 8
        itemImageView.backgroundColor = .tertiarySystemBackground
        itemImageView.isHidden = true
        
        [titleLabel, verifiedBadge, storedLocationLabel, foundLocationLabel, dateLabel, statusLabel, descriptionLabel, itemImageView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            
            itemImageView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            itemImageView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            itemImageView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            itemImageView.heightAnchor.constraint(equalToConstant: 150),
            
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: itemImageView.bottomAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: verifiedBadge.leadingAnchor, constant: -8),
            
            verifiedBadge.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            verifiedBadge.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            storedLocationLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            storedLocationLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            storedLocationLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            foundLocationLabel.topAnchor.constraint(equalTo: storedLocationLabel.bottomAnchor, constant: 4),
            foundLocationLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            foundLocationLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            statusLabel.topAnchor.constraint(equalTo: foundLocationLabel.bottomAnchor, constant: 6),
            statusLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: dateLabel.leadingAnchor, constant: -8),
            
            dateLabel.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            dateLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            
            descriptionLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            descriptionLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            descriptionLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            descriptionLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -12)
        ])
    }
    
    @objc private func verifiedBadgeTapped() {
        let alert = UIAlertController(
            title: "Verified User",
            message: "This post was made by a verified UVA faculty, staff, or student.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        // Find the view controller to present the alert
        if let viewController = self.window?.rootViewController {
            viewController.present(alert, animated: true)
        }
    }
    
    func configure(with item: LostItem) {
        titleLabel.text = item.title
        
        // Show stored location (truncates if too long)
        storedLocationLabel.text = "📦 Stored: \(item.storedAtLocation)"
        
        // Show found location if available (truncates if too long)
        if let foundAt = item.foundAtLocation {
            foundLocationLabel.text = "📍 Found: \(foundAt)"
            foundLocationLabel.isHidden = false
        } else {
            foundLocationLabel.text = nil
            foundLocationLabel.isHidden = true
        }
        
        dateLabel.text = item.date
        descriptionLabel.text = item.description
        
        // Show verified badge
        verifiedBadge.isHidden = !item.isVerifiedUVA
        
        // Show claim status with icon
        switch item.claimStatus {
        case .unclaimed:
            statusLabel.text = "🔓 Unclaimed"
            statusLabel.textColor = .systemGreen
            containerView.alpha = 1.0
        case .pending:
            statusLabel.text = "⏱ Pending Claim"
            statusLabel.textColor = .systemYellow
            containerView.alpha = 1.0
        case .claimed:
            statusLabel.text = "✓ Claimed"
            statusLabel.textColor = .systemGray
            containerView.alpha = 0.6
        }
        
        // Handle image - use preview image
        // Clear previous image immediately to prevent showing stale image from reused cell
        itemImageView.image = nil
        currentImageURL = nil
        
        if let imageURL = item.previewImageURL, let url = URL(string: imageURL) {
            currentImageURL = imageURL  // Track the URL we're loading
            itemImageView.isHidden = false
            itemImageView.constraints.first(where: { $0.firstAttribute == .height })?.constant = 150
            // Load image asynchronously
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                guard let self = self,
                      let data = data,
                      let image = UIImage(data: data),
                      error == nil else { return }
                
                DispatchQueue.main.async {
                    // Only set image if cell is still showing the same item (URL matches)
                    if self.currentImageURL == imageURL {
                        self.itemImageView.image = image
                    }
                }
            }.resume()
        } else {
            itemImageView.isHidden = true
            itemImageView.constraints.first(where: { $0.firstAttribute == .height })?.constant = 0
        }
    }
}

// MARK: - CLLocationManagerDelegate
extension ListViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last {
            currentUserLocation = location
            // Stop updating once we have a location
            locationManager.stopUpdatingLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.startUpdatingLocation()
        case .denied, .restricted:
            print("Location access denied")
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        @unknown default:
            break
        }
    }
}
