//
//  LostItemsViewController.swift
//  HooFoundIt
//
//  Created by Ivan Kisselev on 12/19/24.
//

import UIKit

final class LostItemsViewController: UIViewController {
    
    private let searchBar = UISearchBar()
    private let tableView = UITableView()
    private let postItemButton = UIButton(type: .system)
    
    // Dummy data for lost items
    private let dummyItems = [
        LostItem(title: "iPhone 15 Pro", description: "Lost near Alderman Library. Black case with UVA sticker.", location: "Alderman Library", date: "2024-12-18"),
        LostItem(title: "MacBook Air", description: "Silver MacBook Air with stickers on the back. Last seen in Clemons.", location: "Clemons Library", date: "2024-12-17"),
        LostItem(title: "AirPods Pro", description: "White AirPods Pro in black case. Lost during basketball game.", location: "Mem Gym", date: "2024-12-16"),
        LostItem(title: "UVA Hoodie", description: "Navy blue UVA hoodie with orange lettering. Size L.", location: "Newcomb Hall", date: "2024-12-15"),
        LostItem(title: "Water Bottle", description: "Hydro Flask water bottle, navy blue with UVA logo.", location: "Clark Hall", date: "2024-12-14"),
        LostItem(title: "Textbook", description: "Calculus textbook by Stewart. 8th edition.", location: "Chemistry Building", date: "2024-12-13"),
        LostItem(title: "Keys", description: "Keychain with UVA lanyard and 3 keys. Car key fob included.", location: "Rice Hall", date: "2024-12-12"),
        LostItem(title: "Wallet", description: "Brown leather wallet with student ID and credit cards.", location: "Scott Stadium", date: "2024-12-11")
    ]
    
    private var filteredItems: [LostItem] = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        filteredItems = dummyItems
    }
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "Lost Items"
        
        // Setup search bar
        searchBar.delegate = self
        searchBar.placeholder = "Search lost items..."
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup table view
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(LostItemTableViewCell.self, forCellReuseIdentifier: "LostItemCell")
        tableView.translatesAutoresizingMaskIntoConstraints = false
        
        // Setup post item button
        postItemButton.setTitle("Post New Item", for: .normal)
        postItemButton.backgroundColor = .systemOrange
        postItemButton.setTitleColor(.white, for: .normal)
        postItemButton.layer.cornerRadius = 8
        postItemButton.addTarget(self, action: #selector(postItemTapped), for: .touchUpInside)
        postItemButton.translatesAutoresizingMaskIntoConstraints = false
        
        // Add subviews
        view.addSubview(searchBar)
        view.addSubview(tableView)
        view.addSubview(postItemButton)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            
            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: postItemButton.topAnchor, constant: -16),
            
            postItemButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            postItemButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            postItemButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            postItemButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    @objc private func postItemTapped() {
        let postItemVC = PostItemViewController()
        let navController = UINavigationController(rootViewController: postItemVC)
        present(navController, animated: true)
    }
}

// MARK: - UISearchBarDelegate
extension LostItemsViewController: UISearchBarDelegate {
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        if searchText.isEmpty {
            filteredItems = dummyItems
        } else {
            filteredItems = dummyItems.filter { item in
                item.title.localizedCaseInsensitiveContains(searchText) ||
                item.description.localizedCaseInsensitiveContains(searchText) ||
                item.location.localizedCaseInsensitiveContains(searchText)
            }
        }
        tableView.reloadData()
    }
    
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}

// MARK: - UITableViewDataSource
extension LostItemsViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredItems.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "LostItemCell", for: indexPath) as! LostItemTableViewCell
        cell.configure(with: filteredItems[indexPath.row])
        return cell
    }
}

// MARK: - UITableViewDelegate
extension LostItemsViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 100
    }
}

// MARK: - LostItem Model
struct LostItem {
    let title: String
    let description: String
    let location: String
    let date: String
}

// MARK: - Custom Table View Cell
class LostItemTableViewCell: UITableViewCell {
    
    private let titleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let locationLabel = UILabel()
    private let dateLabel = UILabel()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textColor = .label
        
        descriptionLabel.font = .systemFont(ofSize: 14)
        descriptionLabel.textColor = .secondaryLabel
        descriptionLabel.numberOfLines = 2
        
        locationLabel.font = .systemFont(ofSize: 12, weight: .medium)
        locationLabel.textColor = .systemOrange
        
        dateLabel.font = .systemFont(ofSize: 12)
        dateLabel.textColor = .tertiaryLabel
        
        [titleLabel, descriptionLabel, locationLabel, dateLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            descriptionLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            descriptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            descriptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            locationLabel.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 8),
            locationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            
            dateLabel.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 8),
            dateLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        ])
    }
    
    func configure(with item: LostItem) {
        titleLabel.text = item.title
        descriptionLabel.text = item.description
        locationLabel.text = "📍 \(item.location)"
        dateLabel.text = item.date
    }
}
