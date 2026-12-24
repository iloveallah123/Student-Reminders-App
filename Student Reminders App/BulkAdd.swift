//
//  BulkAdd.swift
//  Student Reminders App
//
//  Created by Muhammad Hussein on 12/9/26.
//

import SwiftUI
import UIKit

struct BulkImportPayload {
    let text: String
    let imageDataList: [Data]
    
    var base64Images: [String] {
        imageDataList.map { $0.base64EncodedString() }
    }
}

struct BulkAdd: View {
    @Binding var showBulkPopup: Bool
    var onSubmit: (BulkImportPayload) async throws -> String
    
    @State private var inputText: String = ""
    @State private var pastedImages: [UIImage] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        ZStack {
            // Top-right close button
            Button {
                showBulkPopup = false
            } label: {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 40))
            }
            .disabled(isLoading)
            .controlSize(.extraLarge)
            .bold()
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            
            VStack {
                Text("Bulk Import")
                    .font(.system(size: 40))
                    .padding(.bottom, 10)
                    .bold()
                
                VStack(alignment: .leading, spacing: 8) {
                    if !pastedImages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(pastedImages.enumerated()), id: \.offset) { index, img in
                                    ZStack(alignment: .topTrailing) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 80, height: 80)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                        
                                        Button {
                                            pastedImages.remove(at: index)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(.white, .black.opacity(0.7))
                                        }
                                        .padding(4)
                                    }
                                }
                            }
                        }
                    }
                    
                    // Text box that accepts both text and pasted screenshots
                    PasteableTextBox(
                        text: $inputText,
                        placeholder: "Paste text or screenshots...",
                        onImagePaste: { image in
                            self.pastedImages.append(image)
                        }
                    )
                    .frame(minHeight: 140, maxHeight: 240)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                )
                .padding(.horizontal)
                
                // Submit button to package and pass the data out
                Button {
                    let compressedImages = pastedImages.compactMap { image in
                        image.jpegData(compressionQuality: 0.8)
                    }
                    
                    let payload = BulkImportPayload(
                        text: inputText,
                        imageDataList: compressedImages
                    )
                    
                    isLoading = true
                    errorMessage = nil

                    Task {
                        defer {
                            isLoading = false
                        }

                        do {
                            let result = try await onSubmit(payload)
                            print(result)
                            showBulkPopup = false
                        } catch {
                            errorMessage = "Import failed. Please try again."
                            print("Error:", error)
                        }
                    }
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView()
                            Text("Extracting assignments...")
                        } else {
                            Text("Import")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && pastedImages.isEmpty)
                .padding(.horizontal)
                .padding(.top, 12)
                
                if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
            }
        }
    }
}

// Helper view to allow pasting images directly into the text box on iOS
struct PasteableTextBox: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var onImagePaste: (UIImage) -> Void

    func makeUIView(context: Context) -> CustomPasteTextView {
        let textView = CustomPasteTextView()
        textView.font = .preferredFont(forTextStyle: .body)
        textView.backgroundColor = .clear
        textView.delegate = context.coordinator
        textView.onImagePaste = onImagePaste
        
        let placeholderLabel = UILabel()
        placeholderLabel.text = placeholder
        placeholderLabel.font = .preferredFont(forTextStyle: .body)
        placeholderLabel.textColor = .placeholderText
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        textView.addSubview(placeholderLabel)
        
        NSLayoutConstraint.activate([
            placeholderLabel.topAnchor.constraint(equalTo: textView.topAnchor, constant: 8),
            placeholderLabel.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: 5)
        ])
        context.coordinator.placeholderLabel = placeholderLabel
        
        return textView
    }

    func updateUIView(_ uiView: CustomPasteTextView, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        context.coordinator.placeholderLabel?.isHidden = !text.isEmpty
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    class Coordinator: NSObject, UITextViewDelegate {
        var parent: PasteableTextBox
        weak var placeholderLabel: UILabel?
        init(_ parent: PasteableTextBox) { self.parent = parent }
        
        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            placeholderLabel?.isHidden = !textView.text.isEmpty
        }
    }
}

class CustomPasteTextView: UITextView {
    var onImagePaste: ((UIImage) -> Void)?

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)) && UIPasteboard.general.hasImages {
            return true
        }
        return super.canPerformAction(action, withSender: sender)
    }

    override func paste(_ sender: Any?) {
        if let image = UIPasteboard.general.image {
            onImagePaste?(image)
        } else {
            super.paste(sender)
        }
    }
}

#Preview {
    BulkAdd(showBulkPopup: .constant(true)) { payload in
        try await Task.sleep(for: .seconds(3))
        return "Fake AI response"
    }
}
