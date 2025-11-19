//
//  AIAssistService.swift
//  HooFoundIt
//
//  AI service for analyzing lost item images using Gemini
//

import UIKit
import FirebaseCore

// Note: To use Vertex AI through Firebase, you need to enable the Vertex AI API
// in your Google Cloud Console and ensure your Firebase project is linked.
// For now, we'll provide a placeholder that shows the user how to set it up.

struct ItemDetails: Codable {
    let title: String
    let description: String
    let category: String?
    
    enum CodingKeys: String, CodingKey {
        case title
        case description
        case category
    }
}

class AIAssistService {
    static let shared = AIAssistService()
    
    private var apiKey: String?
    
    private init() {}
    
    // Configure with Google API key for Gemini
    func configure(apiKey: String) {
        self.apiKey = apiKey
    }
    
    // Analyze image and return item details using Google's Gemini API
    func analyzeImage(_ image: UIImage, completion: @escaping (Result<ItemDetails, Error>) -> Void) {
        guard let apiKey = apiKey, !apiKey.isEmpty else {
            completion(.failure(NSError(domain: "AIAssistService", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "AI service not configured",
                NSLocalizedRecoverySuggestionErrorKey: "Please provide a Google Gemini API key"
            ])))
            return
        }
        
        // Convert image to base64
        guard let imageData = image.jpegData(compressionQuality: 0.7),
              let base64Image = imageData.base64EncodedString().addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            completion(.failure(NSError(domain: "AIAssistService", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to process image"])))
            return
        }
        
        // Create API request (using v1beta API with gemini-2.5-flash - stable multimodal model)
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let prompt = """
        Analyze this image of a lost item and provide information in this exact JSON format:
        {"title":"brief title (max 40 chars)","description":"detailed description (max 200 chars)","category":"Electronics/Clothing/Accessories/Books/Keys/Other"}
        
        Be specific about colors, materials, brand if visible, and distinctive features. Return ONLY valid JSON.
        """
        
        let jsonBody: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt],
                        [
                            "inline_data": [
                                "mime_type": "image/jpeg",
                                "data": base64Image
                            ]
                        ]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.7,
                "maxOutputTokens": 2048
            ]
        ]
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: jsonBody)
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
                return
            }
            
            guard let data = data else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "AIAssistService", code: -3, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                }
                return
            }
            
            // Parse Gemini API response
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    
                    // Check for API errors first
                    if let error = json["error"] as? [String: Any],
                       let message = error["message"] as? String {
                        print("❌ Gemini API Error: \(message)")
                        DispatchQueue.main.async {
                            completion(.failure(NSError(domain: "AIAssistService", code: -5, userInfo: [
                                NSLocalizedDescriptionKey: "API Error",
                                NSLocalizedRecoverySuggestionErrorKey: message
                            ])))
                        }
                        return
                    }
                    
                    // Parse successful response
                    if let candidates = json["candidates"] as? [[String: Any]],
                       let firstCandidate = candidates.first,
                       let content = firstCandidate["content"] as? [String: Any],
                       let parts = content["parts"] as? [[String: Any]],
                       let firstPart = parts.first,
                       let text = firstPart["text"] as? String {
                        
                        print("📄 AI Response: \(text)")
                        
                        // Extract and parse JSON from response
                        let jsonData = self.extractJSON(from: text)
                        let decoder = JSONDecoder()
                        
                        do {
                            let itemDetails = try decoder.decode(ItemDetails.self, from: jsonData)
                            DispatchQueue.main.async {
                                completion(.success(itemDetails))
                            }
                        } catch {
                            print("⚠️ JSON parsing error: \(error)")
                            DispatchQueue.main.async {
                                completion(.failure(NSError(domain: "AIAssistService", code: -4, userInfo: [NSLocalizedDescriptionKey: "AI Autocomplete failed, please try again."])))
                            }
                        }
                    } else {
                        print("⚠️ Unexpected API response format")
                        if let jsonString = String(data: data, encoding: .utf8) {
                            print("📄 Full API Response: \(jsonString)")
                        }
                        DispatchQueue.main.async {
                            completion(.failure(NSError(domain: "AIAssistService", code: -5, userInfo: [NSLocalizedDescriptionKey: "AI Autocomplete failed, please try again."])))
                        }
                    }
                } else {
                    print("❌ Failed to parse response as JSON")
                    if let jsonString = String(data: data, encoding: .utf8) {
                        print("📄 Raw Response: \(jsonString)")
                    }
                    DispatchQueue.main.async {
                        completion(.failure(NSError(domain: "AIAssistService", code: -6, userInfo: [NSLocalizedDescriptionKey: "AI Autocomplete failed, please try again."])))
                    }
                }
            } catch {
                print("❌ Exception parsing response: \(error)")
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }.resume()
    }
    
    // Extract JSON from response (handles cases where AI adds extra text)
    private func extractJSON(from text: String) -> Data {
        // Try to find JSON object in the text
        if let startIndex = text.firstIndex(of: "{"),
           let endIndex = text.lastIndex(of: "}") {
            let jsonString = String(text[startIndex...endIndex])
            return jsonString.data(using: .utf8) ?? Data()
        }
        
        // If no braces found, return the whole text as data
        return text.data(using: .utf8) ?? Data()
    }
}

