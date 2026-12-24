//
//  OpenRouterService.swift
//  Student Reminders App
//
//  Created by Muhammad Hussein on 12/24/26.
//

import Foundation

struct OpenRouterService{
    
    //setting model
    let model = "nvidia/nemotron-3.5-lightning:free"
    
    //setting endppoint
    let endpoint = URL(
        string: "https://openrouter.ai/api/v1/chat/completions"
    )!
    
    var currentDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "EEEE, yyyy-MM-dd HH:mm:ss"

        return formatter.string(from: Date())
    }
    
    //prompt for the agent
    var systemPrompt: String { """
        
        Current local date and time: \(currentDate)
        User's timezone: \(TimeZone.current.identifier)
        
        Your job is to take bulk text and turn it into a JSON of assignment data. If there are screenshots you must extract the text from the screenshots. Take the text and extract the assignment name, class name, due date, and assign a class color to it that matches its vibe.
            If there are multiple assignments for 1 class, group them under the same class category, icon, and color. Here's an example of what the JSON block should look like:
                        [{"className":"AP Biology","icon":"leaf","classColor":"green","assignments":[{"name":"Chapter 7 Reading Guide","date":"2027-01-15","time":"23:59"},{"name":"Photosynthesis Lab","date":"2027-01-18","time":null}]},{"className":null,"icon":"book","classColor":"blue","assignments":[{"name":"Module 24 - pg. 295","date":null,"time":null}]}]
                - Generate one icon and color per class.
                - Only create one group per distinct class.
                - Group assignments without a class under null.
                - Always return an array, even when there's only one class.
                - Keep the JSON compact.
            Use SF Symbols for the icon. Don't return hexadecimal colors, return a color as a string like "red" that swift can convert later. Don't wrap the JSON in markdown code fences. Use these formats for date:
                    - Date: YYYY-MM-DD
                    - Time: HH:mm (24-hour time)
                    - Missing date: null
                    - Missing time: null
            Calculate due dates based on wording and current time. Example: "Assignment due tomorrow at 11:59 PM". Calculate when that date is and set it in the JSON. 
            If there is no class name indicated, set it to null. Things like chapters, module numbers, page numbers, all of these are assignment information and depending on how necessary they are should be included in the assignment name NOT the class name. A class name is something like English, Math, APES (ap environmental science), AP chemistry, dual credit math, MATH 1314, etc.
        
        """
    }
    
    //preparing request
    func sendRequest(text:String) async throws -> String{
        guard let apiKey = ProcessInfo.processInfo.environment [ //checks that API key exists
            "OPENROUTER_API_KEY"
        ], !apiKey.isEmpty else{
            throw URLError(.userAuthenticationRequired)
        }
        
        //creates request
        var request = URLRequest(url:endpoint)
        
        //post request
        request.httpMethod = "POST"
        
        //identifies our account
        request.setValue(
            "Bearer \(apiKey)",
            forHTTPHeaderField: "Authorization"
        )
        
        //sending json
        request.setValue(
            "application/json",
            forHTTPHeaderField: "Content-Type"
        )
        
        
        
        //giving agent information
        let body: [String: Any] = [
            "model": model,
            "reasoning": ["enabled": false],
            "messages": [
                [
                    //instructions for the agent
                    "role": "system",
                    "content": systemPrompt
                ],
                [
                    //data the user pastes in
                    "role": "user",
                    "content": text
                ]
            ]
        ]
        request.httpBody = try JSONSerialization.data(
            withJSONObject: body
        )
        
        
        let startTime = Date()
        print("Sending request to OpenRouter...")
        print("Waiting for AI response...")
        
        //sending the information
        let (data, response) = try await URLSession.shared.data(
            for: request
        )
        
        let duration = Date().timeIntervalSince(startTime)
        print("📡 Response received in \(String(format: "%.2f", duration)) seconds")
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            print("API ERROR:", String(decoding: data, as: UTF8.self))
            throw URLError(.badServerResponse)
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        
        if let usage = json?["usage"] as? [String: Any] {
            print("Input tokens:", usage["prompt_tokens"] ?? 0)
            print("Output tokens:", usage["completion_tokens"] ?? 0)
        }

        let modelUsed = json?["model"] as? String
        let choices = json?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        let content = message?["content"] as? String

        print("\n========== AI RESPONSE ==========")
        print("Model: \(modelUsed ?? "Unknown")\n")

        return content ?? "No response received"
    }
    
}
