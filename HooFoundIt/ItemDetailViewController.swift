//
//  ItemDetailViewController.swift
//  HooFoundIt
//
//  Detailed view for an item with image gallery
//

import UIKit
import FirebaseAuth
import FirebaseFirestore

final class ItemDetailViewController: UIViewController {
    
    private let item: LostItem
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let imagesCollectionView: UICollectionView
    private let pageControl = UIPageControl()
    
    private let titleLabel = UILabel()
    private let verifiedBadge = UIButton(type: .system)
    private let statusLabel = UILabel()
    private let storedAtLocationLabel = UILabel()
    private let foundAtLocationLabel = UILabel()
    private let dateLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let contactLabel = UILabel()
    private let claimButton = UIButton(type: .system)
    
    init(item: LostItem) {
        self.item = item
        
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        self.imagesCollectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Item Details"
        view.backgroundColor = .systemBackground
        
        setupUI()
        configure()
    }
    
    private func setupUI() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        
        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)
        
        // Image collection view
        imagesCollectionView.isPagingEnabled = true
        imagesCollectionView.showsHorizontalScrollIndicator = false
        imagesCollectionView.backgroundColor = .secondarySystemBackground
        imagesCollectionView.delegate = self
        imagesCollectionView.dataSource = self
        imagesCollectionView.register(ImageCell.self, forCellWithReuseIdentifier: "ImageCell")
        imagesCollectionView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imagesCollectionView)
        
        // Page control
        pageControl.currentPageIndicatorTintColor = .systemOrange
        pageControl.pageIndicatorTintColor = .systemGray
        pageControl.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(pageControl)
        
        // Title and badge stack
        let titleStack = UIStackView()
        titleStack.axis = .horizontal
        titleStack.spacing = 8
        titleStack.alignment = .center
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        
        titleLabel.font = .systemFont(ofSize: 24, weight: .bold)
        titleLabel.numberOfLines = 0
        titleStack.addArrangedSubview(titleLabel)
        
        verifiedBadge.setTitle("✓", for: .normal)
        verifiedBadge.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        verifiedBadge.setTitleColor(.systemBlue, for: .normal)
        verifiedBadge.backgroundColor = .systemBlue.withAlphaComponent(0.15)
        verifiedBadge.layer.cornerRadius = 12
        verifiedBadge.widthAnchor.constraint(equalToConstant: 28).isActive = true
        verifiedBadge.heightAnchor.constraint(equalToConstant: 28).isActive = true
        verifiedBadge.addTarget(self, action: #selector(showVerifiedMessage), for: .touchUpInside)
        verifiedBadge.isHidden = true
        titleStack.addArrangedSubview(verifiedBadge)
        
        contentView.addSubview(titleStack)
        
        // Status label
        statusLabel.font = .systemFont(ofSize: 16, weight: .medium)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(statusLabel)
        
        // Stored At Location label
        storedAtLocationLabel.font = .systemFont(ofSize: 16)
        storedAtLocationLabel.textColor = .secondaryLabel
        storedAtLocationLabel.numberOfLines = 0
        storedAtLocationLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(storedAtLocationLabel)
        
        // Found At Location label (optional)
        foundAtLocationLabel.font = .systemFont(ofSize: 16)
        foundAtLocationLabel.textColor = .secondaryLabel
        foundAtLocationLabel.numberOfLines = 0
        foundAtLocationLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(foundAtLocationLabel)
        
        // Date label
        dateLabel.font = .systemFont(ofSize: 16)
        dateLabel.textColor = .secondaryLabel
        dateLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(dateLabel)
        
        // Description label
        descriptionLabel.font = .systemFont(ofSize: 16)
        descriptionLabel.numberOfLines = 0
        descriptionLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(descriptionLabel)
        
        // Contact label
        contactLabel.font = .systemFont(ofSize: 16)
        contactLabel.textColor = .secondaryLabel
        contactLabel.numberOfLines = 0
        contactLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(contactLabel)
        
        // Claim button
        claimButton.setTitle("Submit Claim", for: .normal)
        claimButton.backgroundColor = .systemOrange
        claimButton.setTitleColor(.white, for: .normal)
        claimButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        claimButton.layer.cornerRadius = 12
        claimButton.addTarget(self, action: #selector(submitClaim), for: .touchUpInside)
        claimButton.translatesAutoresizingMaskIntoConstraints = false
        claimButton.isHidden = true
        contentView.addSubview(claimButton)
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            imagesCollectionView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imagesCollectionView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imagesCollectionView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imagesCollectionView.heightAnchor.constraint(equalToConstant: 300),
            
            pageControl.topAnchor.constraint(equalTo: imagesCollectionView.bottomAnchor, constant: 8),
            pageControl.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            
            titleStack.topAnchor.constraint(equalTo: pageControl.bottomAnchor, constant: 16),
            titleStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            titleStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            statusLabel.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            storedAtLocationLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),
            storedAtLocationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            storedAtLocationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            foundAtLocationLabel.topAnchor.constraint(equalTo: storedAtLocationLabel.bottomAnchor, constant: 8),
            foundAtLocationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            foundAtLocationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            dateLabel.topAnchor.constraint(equalTo: foundAtLocationLabel.bottomAnchor, constant: 8),
            dateLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            dateLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            descriptionLabel.topAnchor.constraint(equalTo: dateLabel.bottomAnchor, constant: 20),
            descriptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            descriptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            contactLabel.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 20),
            contactLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            contactLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            claimButton.topAnchor.constraint(equalTo: contactLabel.bottomAnchor, constant: 24),
            claimButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            claimButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            claimButton.heightAnchor.constraint(equalToConstant: 50),
            claimButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20)
        ])
    }
    
    private func configure() {
        titleLabel.text = item.title
        verifiedBadge.isHidden = !item.isVerifiedUVA
        storedAtLocationLabel.text = "📦 Stored at: \(item.storedAtLocation)"
        
        if let foundAt = item.foundAtLocation {
            foundAtLocationLabel.text = "📍 Found at: \(foundAt)"
            foundAtLocationLabel.isHidden = false
        } else {
            foundAtLocationLabel.isHidden = true
        }
        
        dateLabel.text = "📅 \(item.date)"
        descriptionLabel.text = item.description
        
        if let contact = item.contact, !contact.isEmpty {
            contactLabel.text = "📧 Contact: \(contact)"
        } else {
            contactLabel.isHidden = true
        }
        
        // Status
        switch item.claimStatus {
        case .unclaimed:
            statusLabel.text = "🔓 Unclaimed"
            statusLabel.textColor = .systemGreen
        case .pending:
            statusLabel.text = "⏱ Pending Claim"
            statusLabel.textColor = .systemYellow
        case .claimed:
            statusLabel.text = "✓ Claimed"
            statusLabel.textColor = .systemGray
        }
        
        // Show claim button if eligible (not the poster and item is unclaimed or pending)
        if let currentUser = Auth.auth().currentUser,
           (item.claimStatus == .unclaimed || item.claimStatus == .pending) {
            // Only show if current user is not the poster
            if let posterEmail = item.posterEmail {
                claimButton.isHidden = (posterEmail == currentUser.email)
            } else {
                // If no poster email, allow claiming
                claimButton.isHidden = false
            }
        }
        
        // Configure page control
        pageControl.numberOfPages = item.allImageURLs.count
        pageControl.isHidden = item.allImageURLs.count <= 1
        
        imagesCollectionView.reloadData()
    }
    
    @objc private func showVerifiedMessage() {
        let alert = UIAlertController(
            title: "Verified User",
            message: "This post was made by a verified UVA faculty, staff, or student.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    @objc private func submitClaim() {
        guard let currentUserEmail = Auth.auth().currentUser?.email,
              let posterEmail = item.posterEmail,
              let itemID = item.documentID else {
            showAlert(title: "Error", message: "Unable to submit claim. Please try again.")
            return
        }
        
        let db = Firestore.firestore()
        
        let claimData: [String: Any] = [
            "itemID": itemID,
            "itemTitle": item.title,
            "claimerEmail": currentUserEmail,
            "posterEmail": posterEmail,
            "status": "pending",
            "timestamp": FieldValue.serverTimestamp()
        ]
        
        print("📝 Creating claim: \(currentUserEmail) wants \(item.title) from \(posterEmail)")
        
        db.collection("claimRequests").addDocument(data: claimData) { [weak self] error in
            if let error = error {
                print("❌ Error submitting claim: \(error.localizedDescription)")
                print("❌ Error code: \((error as NSError).code)")
                self?.showAlert(title: "Error", message: "Failed to submit claim. Please try again.")
                return
            }
            
            print("✅ Claim document created successfully")
            
            db.collection("lostItems").document(itemID).updateData([
                "claimStatus": ClaimStatus.pending.rawValue
            ]) { error in
                if let error = error {
                    print("❌ Error updating item status: \(error.localizedDescription)")
                }
                
                print("✅ Claim submitted successfully")
                self?.showAlert(title: "Success", message: "Your claim has been submitted!") {
                    self?.navigationController?.popViewController(animated: true)
                }
                
                NotificationCenter.default.post(name: .lostItemsDidUpdate, object: nil)
            }
        }
    }
    
    private func showAlert(title: String, message: String, completion: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion?() })
        present(alert, animated: true)
    }
}

// MARK: - UICollectionViewDataSource
extension ItemDetailViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return max(item.allImageURLs.count, 1) // At least show placeholder
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ImageCell", for: indexPath) as! ImageCell
        
        if indexPath.item < item.allImageURLs.count {
            cell.configure(with: item.allImageURLs[indexPath.item])
        } else {
            cell.configurePlaceholder()
        }
        
        return cell
    }
}

// MARK: - UICollectionViewDelegate
extension ItemDetailViewController: UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        return collectionView.bounds.size
    }
    
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let pageWidth = scrollView.frame.width
        let currentPage = Int((scrollView.contentOffset.x + pageWidth / 2) / pageWidth)
        pageControl.currentPage = currentPage
    }
}

// MARK: - Image Cell
final class ImageCell: UICollectionViewCell {
    private let imageView = UIImageView()
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.backgroundColor = .secondarySystemBackground
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)
        
        activityIndicator.hidesWhenStopped = true
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(activityIndicator)
        
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            
            activityIndicator.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }
    
    func configure(with imageURLString: String) {
        imageView.image = nil
        activityIndicator.startAnimating()
        
        guard let url = URL(string: imageURLString) else {
            configurePlaceholder()
            return
        }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            DispatchQueue.main.async {
                self?.activityIndicator.stopAnimating()
                
                if let data = data, let image = UIImage(data: data) {
                    self?.imageView.image = image
                } else {
                    self?.configurePlaceholder()
                }
            }
        }.resume()
    }
    
    func configurePlaceholder() {
        activityIndicator.stopAnimating()
        imageView.image = UIImage(systemName: "photo")
        imageView.tintColor = .systemGray
        imageView.contentMode = .center
    }
}
