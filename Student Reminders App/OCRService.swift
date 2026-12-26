//
//  OCRService.swift
//  Student Reminders App
//
//  Created by Muhammad Hussein on 12/25/26.
//

import Foundation
import Vision
import UIKit
import PhotosUI

struct OCRService {
    func extractText(from ImageData: Data) async throws -> String{
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        let results = try await request.perform(on: ImageData)
        
        var lines: [String] = []
        
        for result in results{
            if let text = result.topCandidates(1).first?.string{
                lines.append(text)
            }
        }
        
        return lines.joined(separator: "\n")
    }
}
