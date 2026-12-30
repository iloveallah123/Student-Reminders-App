import SwiftUI
import UIKit
import PhotosUI
import AVFoundation
import PDFKit
import UniformTypeIdentifiers

struct BulkImportPayload {
    let text: String
    let imageDataList: [Data]

    var base64Images: [String] {
        imageDataList.map { $0.base64EncodedString() }
    }
}

struct PDFAttachment: Identifiable {
    let id = UUID()
    let fileName: String
    let text: String
}

struct BulkAdd: View {
    @Binding var showBulkPopup: Bool
    var onSubmit: (BulkImportPayload) async throws -> String

    @State private var inputText = ""
    @State private var pastedImages: [UIImage] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var showPhotoPicker = false
    @State private var showCamera = false

    @State private var showFilePicker = false
    @State private var attachedPDFs: [PDFAttachment] = []

    var body: some View {
        ZStack {
            // Close button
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
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .topTrailing
            )

            VStack {
                Text("Bulk Import")
                    .font(.system(size: 40))
                    .padding(.bottom, 10)
                    .bold()

                VStack(alignment: .leading, spacing: 8) {

                    // Image previews
                    if !pastedImages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(
                                    Array(pastedImages.enumerated()),
                                    id: \.offset
                                ) { index, img in
                                    ZStack(alignment: .topTrailing) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 80, height: 80)
                                            .clipShape(
                                                RoundedRectangle(cornerRadius: 8)
                                            )

                                        Button {
                                            pastedImages.remove(at: index)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(
                                                    .white,
                                                    .black.opacity(0.7)
                                                )
                                        }
                                        .padding(4)
                                    }
                                }
                            }
                        }
                    }

                    // PDF previews
                    if !attachedPDFs.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(attachedPDFs) { pdf in
                                    HStack(spacing: 8) {
                                        Image(systemName: "doc.fill")
                                            .font(.title2)
                                            .foregroundStyle(.red)

                                        VStack(alignment: .leading) {
                                            Text(pdf.fileName)
                                                .font(.subheadline)
                                                .fontWeight(.medium)
                                                .lineLimit(1)
                                                .truncationMode(.middle)

                                            Text("PDF Document")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }

                                        Spacer(minLength: 4)

                                        Button {
                                            attachedPDFs.removeAll {
                                                $0.id == pdf.id
                                            }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(10)
                                    .frame(width: 220)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(
                                                Color(.secondarySystemBackground)
                                            )
                                    )
                                }
                            }
                        }
                    }

                    // Text and screenshot input
                    PasteableTextBox(
                        text: $inputText,
                        placeholder: "Paste text or screenshots...",
                        onImagePaste: { image in
                            pastedImages.append(image)
                        }
                    )
                    .frame(minHeight: 140, maxHeight: 240)

                    // Attachment menu
                    Menu {
                        Button {
                            errorMessage = nil

                            if !UIImagePickerController
                                .isSourceTypeAvailable(.camera) {
                                errorMessage = "Camera is unavailable on this device."
                                return
                            }

                            Task {
                                let granted = await AVCaptureDevice
                                    .requestAccess(for: .video)

                                if granted {
                                    showCamera = true
                                } else {
                                    errorMessage = "Please enable camera access in Settings."
                                }
                            }
                        } label: {
                            Label("Take Photo", systemImage: "camera")
                        }

                        Button {
                            showPhotoPicker = true
                        } label: {
                            Label(
                                "Photo Library",
                                systemImage: "photo.on.rectangle.angled"
                            )
                        }

                        Button {
                            showFilePicker = true
                        } label: {
                            Label("Choose Files", systemImage: "folder")
                        }

                    } label: {
                        Image(systemName: "plus.circle")
                            .font(.system(size: 30))
                    }
                }
                .disabled(isLoading || !selectedPhotos.isEmpty)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                )
                .padding(.horizontal)

                // Import button
                Button {
                    let compressedImages = pastedImages.compactMap { image in
                        image.jpegData(compressionQuality: 0.8)
                    }

                    guard compressedImages.count == pastedImages.count else {
                        errorMessage = "Couldn't process one of the images."
                        return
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
                            let ocr = OCRService()

                            // Start with manually entered text
                            var allText: [String] = [payload.text]

                            // Add text extracted from PDFs
                            allText.append(
                                contentsOf: attachedPDFs.map { $0.text }
                            )

                            // Extract text from images
                            for image in payload.imageDataList {
                                let extractedText = try await ocr.extractText(
                                    from: image
                                )

                                allText.append(extractedText)
                            }

                            // Combine everything into one string
                            let combinedText = allText
                                .joined(separator: "\n\n")
                                .trimmingCharacters(in: .whitespacesAndNewlines)

                            guard !combinedText.isEmpty else {
                                errorMessage = "No readable text was found."
                                return
                            }

                            print("========== COMBINED TEXT ==========")
                            print(combinedText)

                            let combinedPayload = BulkImportPayload(
                                text: combinedText,
                                imageDataList: []
                            )

                            // Send everything to OpenRouter
                            let result = try await onSubmit(combinedPayload)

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
                .disabled(
                    isLoading ||
                    !selectedPhotos.isEmpty ||
                    (
                        inputText.trimmingCharacters(
                            in: .whitespacesAndNewlines
                        ).isEmpty &&
                        pastedImages.isEmpty &&
                        attachedPDFs.isEmpty
                    )
                )
                .padding(.horizontal)
                .padding(.top, 12)

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                }
            }
        }
        .interactiveDismissDisabled(isLoading)

        // Camera
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                pastedImages.append(image)
                showCamera = false
            }
            .ignoresSafeArea()
        }

        // Photo library
        .photosPicker(
            isPresented: $showPhotoPicker,
            selection: $selectedPhotos,
            maxSelectionCount: 10,
            selectionBehavior: .ordered,
            matching: .images
        )
        .onChange(of: selectedPhotos) { _, newPhotos in
            guard !newPhotos.isEmpty else {
                return
            }

            errorMessage = nil

            Task {
                for photo in newPhotos {
                    do {
                        if let data = try await photo.loadTransferable(
                            type: Data.self
                        ),
                           let image = UIImage(data: data) {

                            pastedImages.append(image)

                        } else {
                            errorMessage = "Couldn't read one of the photos."
                        }
                    } catch {
                        errorMessage = "Failed to load photo."
                        print("Photo error:", error)
                    }
                }

                selectedPhotos = []
            }
        }

        // PDF file importer
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: true
        ) { result in
            errorMessage = nil

            do {
                let urls = try result.get()

                for url in urls {
                    guard url.startAccessingSecurityScopedResource() else {
                        errorMessage = "Couldn't access this PDF."
                        continue
                    }

                    defer {
                        url.stopAccessingSecurityScopedResource()
                    }

                    if let document = PDFDocument(url: url),
                       let text = document.string,
                       !text.trimmingCharacters(
                           in: .whitespacesAndNewlines
                       ).isEmpty {

                        attachedPDFs.append(
                            PDFAttachment(
                                fileName: url.lastPathComponent,
                                text: text
                            )
                        )

                        print("PDF extracted: \(url.lastPathComponent)")
                        print("Character count: \(text.count)")

                    } else {
                        errorMessage = "Couldn't extract text from \(url.lastPathComponent)."
                    }
                }

            } catch {
                errorMessage = "Failed to import PDF."
                print("PDF error:", error)
            }
        }
    }
}

// Text box supporting pasted images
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
            placeholderLabel.topAnchor.constraint(
                equalTo: textView.topAnchor,
                constant: 8
            ),
            placeholderLabel.leadingAnchor.constraint(
                equalTo: textView.leadingAnchor,
                constant: 5
            )
        ])

        context.coordinator.placeholderLabel = placeholderLabel

        return textView
    }

    func updateUIView(_ uiView: CustomPasteTextView, context: Context) {
        context.coordinator.parent = self

        if uiView.text != text {
            uiView.text = text
        }

        uiView.onImagePaste = onImagePaste
        uiView.isEditable = context.environment.isEnabled
        uiView.isUserInteractionEnabled = context.environment.isEnabled

        context.coordinator.placeholderLabel?.isHidden = !text.isEmpty
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UITextViewDelegate {
        var parent: PasteableTextBox
        weak var placeholderLabel: UILabel?

        init(_ parent: PasteableTextBox) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            placeholderLabel?.isHidden = !textView.text.isEmpty
        }
    }
}

// Custom paste handling
class CustomPasteTextView: UITextView {
    var onImagePaste: ((UIImage) -> Void)?

    override func canPerformAction(
        _ action: Selector,
        withSender sender: Any?
    ) -> Bool {
        if action == #selector(paste(_:)) &&
            UIPasteboard.general.hasImages {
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
