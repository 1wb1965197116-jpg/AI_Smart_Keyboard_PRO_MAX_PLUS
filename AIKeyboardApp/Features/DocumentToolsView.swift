import SwiftUI
import UIKit
import Security
import PDFKit
import UniformTypeIdentifiers
import Vision
import VisionKit
import ZIPFoundation

private enum LocalSecureStore {
    static func save(_ value: String, key: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func load(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

private struct AutofillProfile: Codable {
    var fullName = ""
    var preferredName = ""
    var email = ""
    var phone = ""
    var addressLine1 = ""
    var addressLine2 = ""
    var city = ""
    var state = ""
    var postalCode = ""
    var company = ""
    var jobTitle = ""
    var website = ""
}

private struct SignaturePoint: Codable {
    var x: Double
    var y: Double
}

private struct SignatureStroke: Codable {
    var points: [SignaturePoint]
}

private struct SavedSignatureProfile: Codable, Identifiable {
    var id: String
    var name: String
    var strokes: [SignatureStroke]
}

private struct AutofillReviewItem: Identifiable {
    let id: String
    let title: String
    var value: String
    let matchType: String
    var isApproved: Bool = true
}

private struct SavedDocumentRecord: Codable, Identifiable {
    var id: String
    var title: String
    var fileName: String
    var modifiedAt: Date
}

struct DocumentToolsView: View {
    @State private var profileJSON = ""
    @AppStorage("documentTypedSignature") private var savedSignature = ""
    @AppStorage("documentSignatureFont") private var savedSignatureFont = "SnellRoundhand"
    @AppStorage("documentSignatureDrawingJSON") private var savedDrawingJSON = "[]"
    @AppStorage("documentSignatureProfilesJSON") private var signatureProfilesJSON = "[]"
    @AppStorage("documentHistoryJSON") private var documentHistoryJSON = "[]"

    @State private var documentHistory: [SavedDocumentRecord] = []
    @State private var documentHistorySearchText = ""
    @State private var isRenamingHistoryDocument = false
    @State private var historyDocumentToRenameID: String?
    @State private var historyDocumentRenameDraft = ""
    @State private var isConfirmingHistoryDelete = false
    @State private var historyDocumentToDelete: SavedDocumentRecord?
    @State private var documentName = ""
    @State private var signatureProfiles: [SavedSignatureProfile] = []
    @State private var signatureProfileName = "My Signature"
    @State private var selectedSignatureProfileID = ""
    @State private var profile = AutofillProfile()
    @State private var documentText = ""
    @State private var completedDocument = ""
    @State private var autofillReviewItems: [AutofillReviewItem] = []
    @State private var autofillApplicationResults: [String: String] = [:]
    @State private var activeTab = "AutoFill"
    @State private var strokes: [SignatureStroke] = []
    @State private var activeStroke: [SignaturePoint] = []
    @State private var signatureInput = ""
    @State private var signatureFont = "SnellRoundhand"
    @State private var statusMessage: String?
    @State private var exportedSignatureImage: Image?
    @State private var isImportingPDF = false
    @State private var isImportingEditableDocument = false
    @State private var importedDocumentName = ""
    @State private var exportedWordDocumentURL: URL?
    @State private var editableDocumentStatus: String?
    @State private var isShowingCameraScanner = false
    @State private var capturedScanImage: UIImage?
    @State private var capturedScanImages: [UIImage] = []
    @State private var capturedScanPageCount = 0
    @State private var generatedPDFURL: URL?
    @State private var pdfReviewURL: URL?
    @State private var isShowingPDFReview = false
    @State private var pdfStatus: String?
    @State private var isPlacingPDFSignature = false
    @State private var selectedSignaturePage = 0
    @State private var selectedSignaturePoint = CGPoint(x: 0.5, y: 0.5)
    @State private var hasSelectedSignaturePoint = false
    @State private var signatureWidthRatio = 0.34
    @State private var signatureRotationDegrees = 0.0
    @State private var isPlacingTextStamp = false
    @State private var pdfTextStamp = ""
    @State private var textStampFontSize = 18.0

    private let signatureFonts = [
        ("SnellRoundhand", "Handwritten"),
        ("Zapfino", "Calligraphic"),
        ("Georgia-Italic", "Classic"),
        ("AvenirNext-Italic", "Modern")
    ]

    var body: some View {
        VStack(spacing: 0) {
            Picker("Document tools", selection: $activeTab) {
                Text("AutoFill").tag("AutoFill")
                Text("Signature").tag("Signature")
                Text("My Details").tag("My Details")
            }
            .pickerStyle(.segmented)
            .padding()

            if activeTab == "AutoFill" {
                autofillScreen
            } else if activeTab == "Signature" {
                signatureScreen
            } else {
                profileScreen
            }
        }
        .navigationTitle("Document Tools")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadSavedData)
        .alert("Rename saved document", isPresented: $isRenamingHistoryDocument) {
            TextField("Document name", text: $historyDocumentRenameDraft)
            Button("Cancel", role: .cancel) {
                historyDocumentToRenameID = nil
            }
            Button("Save") {
                renameHistoryDocument()
            }
        } message: {
            Text("Choose a name that will help you find this PDF later.")
        }
        .alert("Delete saved PDF?", isPresented: $isConfirmingHistoryDelete) {
            Button("Cancel", role: .cancel) {
                historyDocumentToDelete = nil
            }
            Button("Delete Permanently", role: .destructive) {
                if let item = historyDocumentToDelete {
                    deleteDocument(item)
                }
                historyDocumentToDelete = nil
            }
        } message: {
            Text("This removes the PDF file and its history entry from this iPhone. This action cannot be undone.")
        }
        .sheet(isPresented: $isShowingPDFReview) {
            if let pdfReviewURL {
                NavigationStack {
                    PDFReviewPreviewView(url: pdfReviewURL)
                        .navigationTitle("Review PDF")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { isShowingPDFReview = false }
                            }
                        }
                }
            }
        }
    }

    private var profileScreen: some View {
        Form {
            Section("Personal details") {
                profileField("Full legal name", value: $profile.fullName, contentType: .name)
                profileField("Preferred name", value: $profile.preferredName)
                profileField("Email", value: $profile.email, contentType: .emailAddress, keyboard: .emailAddress)
                profileField("Phone", value: $profile.phone, contentType: .telephoneNumber, keyboard: .phonePad)
            }

            Section("Address") {
                profileField("Street address", value: $profile.addressLine1, contentType: .streetAddressLine1)
                profileField("Apartment / unit", value: $profile.addressLine2, contentType: .streetAddressLine2)
                profileField("City", value: $profile.city)
                profileField("State", value: $profile.state, contentType: .addressState)
                profileField("ZIP / postal code", value: $profile.postalCode, contentType: .postalCode, keyboard: .numbersAndPunctuation)
            }

            Section("Work and business") {
                profileField("Company / business", value: $profile.company, contentType: .organizationName)
                profileField("Job title", value: $profile.jobTitle)
                profileField("Website", value: $profile.website, keyboard: .URL)
            }

            Section {
                Button {
                    saveProfile()
                } label: {
                    Label("Save My Details", systemImage: "checkmark.circle.fill")
                }
                .disabled(!hasProfileData)

                Button("Clear Saved Details", role: .destructive) {
                    profile = AutofillProfile()
                    profileJSON = ""
                    statusMessage = "Saved profile details cleared from this app."
                }
            } footer: {
                Text("Your reusable details are stored in the iPhone Keychain on this device and are not sent to the AI backend. Do not store Social Security numbers, bank or card numbers, passwords, or other highly sensitive identifiers here.")
            }

            if let statusMessage {
                Section { Text(statusMessage).font(.footnote).foregroundStyle(.secondary) }
            }
        }
    }

    private var autofillScreen: some View {
        Form {
            Section("Paste or write a document") {
                TextEditor(text: $documentText)
                    .frame(minHeight: 190)
                    .accessibilityLabel("Document text to autofill")
                Button("Load Sample Form") {
                    documentText = """
                    Full Name: __________
                    Email: __________
                    Phone: __________
                    Street Address: __________
                    City: __________
                    State: __________
                    ZIP Code: __________
                    Company: __________
                    Job Title: __________
                    """
                    completedDocument = ""
                    statusMessage = "Sample form loaded. Add your details under My Details, then tap AutoFill Document."
                }
                Text("AutoFill recognizes supported labels such as Full Name, Email, Phone, Address, City, State, ZIP, Company, and Job Title. It also replaces tokens such as {{FULL_NAME}} and {{EMAIL}}.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Word and text document editor") {
                Button {
                    isImportingEditableDocument = true
                } label: {
                    Label("Import Word, RTF, or Text File", systemImage: "doc.badge.plus")
                }
                if !importedDocumentName.isEmpty {
                    Text("Editing: \(importedDocumentName)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let editableDocumentStatus {
                    Text(editableDocumentStatus).font(.footnote).foregroundStyle(.secondary)
                }
                if !completedDocument.isEmpty {
                    Button {
                        documentText = completedDocument
                        completedDocument = ""
                        editableDocumentStatus = "AutoFilled content moved into the Word editor. You can review and revise it before export."
                    } label: {
                        Label("Use AutoFilled Text in Editor", systemImage: "arrow.down.doc")
                    }
                }
                Button {
                    exportEditedWordDocument()
                } label: {
                    Label("Export Edited Word Document", systemImage: "doc.badge.arrow.up")
                }
                .disabled(documentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let exportedWordDocumentURL {
                    ShareLink(item: exportedWordDocumentURL, preview: SharePreview(exportedWordDocumentURL.lastPathComponent)) {
                        Label("Share Edited Word Document", systemImage: "square.and.arrow.up")
                    }
                }
                Text("Imports .docx, .rtf, and .txt into the editor above. DOCX formatting is converted to editable text; exporting creates a new Word document with basic paragraph formatting. The original file is not overwritten.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Scan a paper form with your camera") {
                Button {
                    guard VNDocumentCameraViewController.isSupported else {
                        pdfStatus = "Document scanning is not supported on this device. Use Choose Fillable PDF to import a scan."
                        return
                    }
                    isShowingCameraScanner = true
                } label: {
                    Label("Scan Document with Camera", systemImage: "camera.viewfinder")
                }
                .disabled(!VNDocumentCameraViewController.isSupported)

                if let capturedScanImage {
                    Image(uiImage: capturedScanImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 180)
                        .frame(maxWidth: .infinity)
                    Text("\(capturedScanPageCount) page(s) captured")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        extractScannedTextIntoEditor()
                    } label: {
                        Label("Extract Scan Text into Editor", systemImage: "text.viewfinder")
                    }
                    .disabled(capturedScanImages.isEmpty)
                    Button {
                        isShowingCameraScanner = true
                    } label: {
                        Label("Retake Document Photo", systemImage: "arrow.counterclockwise.camera")
                    }
                }
                Text("Scan and crop one or more pages with the iPhone document scanner. The app combines up to 30 pages into a PDF, then uses on-device OCR to find supported printed labels and fill them from My Details. Scans and OCR stay on this iPhone unless you choose to share the completed PDF.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if !documentHistory.isEmpty {
                Section("Document history (\(documentHistory.count))") {
                    TextField("Search saved documents", text: $documentHistorySearchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if filteredDocumentHistory.isEmpty {
                        Text("No saved documents match ‘\(documentHistorySearchText)’.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(filteredDocumentHistory) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).font(.body)
                                    Text(item.modifiedAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Open") { reopenDocument(item) }
                                    .buttonStyle(.bordered)
                                Menu {
                                    Button {
                                        historyDocumentToRenameID = item.id
                                        historyDocumentRenameDraft = item.title
                                        isRenamingHistoryDocument = true
                                    } label: {
                                        Label("Rename", systemImage: "pencil")
                                    }
                                    Button {
                                        duplicateHistoryDocument(item)
                                    } label: {
                                        Label("Make a Copy", systemImage: "doc.on.doc")
                                    }
                                    if FileManager.default.fileExists(atPath: historyDirectory.appendingPathComponent(item.fileName).path) {
                                        ShareLink(
                                            item: historyDirectory.appendingPathComponent(item.fileName),
                                            preview: SharePreview(item.title)
                                        ) {
                                            Label("Share PDF", systemImage: "square.and.arrow.up")
                                        }
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                }
                                .accessibilityLabel("More actions for \(item.title)")
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    historyDocumentToDelete = item
                                    isConfirmingHistoryDelete = true
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }

            Section("Fill an existing PDF form") {
                Button {
                    isImportingPDF = true
                } label: {
                    Label("Choose Fillable PDF", systemImage: "doc.text.magnifyingglass")
                }
                if let pdfStatus {
                    Text(pdfStatus).font(.footnote).foregroundStyle(.secondary)
                }
                if let generatedPDFURL {
                    TextField("Document name", text: $documentName)
                        .textInputAutocapitalization(.words)
                    Button {
                        saveCurrentPDFToHistory()
                    } label: {
                        Label("Save to Document History", systemImage: "archivebox")
                    }
                    Button {
                        pdfReviewURL = generatedPDFURL
                        isShowingPDFReview = true
                    } label: {
                        Label("Preview and Review PDF", systemImage: "doc.text.magnifyingglass")
                    }
                    ShareLink(item: generatedPDFURL, preview: SharePreview(generatedPDFURL.lastPathComponent)) {
                        Label("Share AutoFilled PDF", systemImage: "square.and.arrow.up")
                    }
                }
                Text("AutoFill first fills matching interactive PDF fields. If the PDF is scanned or has no form fields, it uses on-device OCR to locate supported labeled lines and add text overlays. Always review the placement.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if let generatedPDFURL {
                    Button {
                        isPlacingPDFSignature = true
                        isPlacingTextStamp = false
                        hasSelectedSignaturePoint = false
                    } label: {
                        Label("Place Handwritten Signature on PDF", systemImage: "signature")
                    }
                    Button {
                        pdfTextStamp = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
                        isPlacingTextStamp = true
                        isPlacingPDFSignature = false
                        hasSelectedSignaturePoint = false
                    } label: {
                        Label("Insert Date or Initials", systemImage: "textformat")
                    }
                    if isPlacingTextStamp {
                        TextField("Enter date, initials, or short text", text: $pdfTextStamp)
                            .textInputAutocapitalization(.characters)
                        HStack {
                            Text("Text size")
                            Slider(value: $textStampFontSize, in: 10...36, step: 1)
                            Text("\(Int(textStampFontSize)) pt")
                                .foregroundStyle(.secondary)
                        }
                        PDFSignaturePlacementView(url: generatedPDFURL) { pageIndex, normalizedPoint in
                            selectedSignaturePage = pageIndex
                            selectedSignaturePoint = normalizedPoint
                            hasSelectedSignaturePoint = true
                        }
                        .frame(height: 300)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.35)))
                        if hasSelectedSignaturePoint {
                            Text("Text position selected on page \(selectedSignaturePage + 1).")
                                .font(.footnote)
                            Button {
                                applyPDFTextStamp()
                            } label: {
                                Label("Apply Text to PDF", systemImage: "checkmark.seal")
                            }
                            .disabled(pdfTextStamp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        Button("Cancel Text Placement") {
                            isPlacingTextStamp = false
                            hasSelectedSignaturePoint = false
                        }
                        .foregroundStyle(.secondary)
                    }
                    if isPlacingPDFSignature {
                        Text("Tap or drag on the PDF to choose the center of your signature. You can repeat this workflow to add another signature.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        PDFSignaturePlacementView(url: generatedPDFURL) { pageIndex, normalizedPoint in
                            selectedSignaturePage = pageIndex
                            selectedSignaturePoint = normalizedPoint
                            hasSelectedSignaturePoint = true
                        }
                        .frame(height: 420)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.35)))
                        if hasSelectedSignaturePoint {
                            Text("Signature position selected on page \(selectedSignaturePage + 1).")
                                .font(.footnote)
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Signature size")
                                    Spacer()
                                    Text("\(Int(signatureWidthRatio * 100))% of page width").foregroundStyle(.secondary)
                                }
                                Slider(value: $signatureWidthRatio, in: 0.15...0.60, step: 0.01)
                                    .accessibilityLabel("Signature size")
                                HStack {
                                    Text("Rotation")
                                    Spacer()
                                    Text("\(Int(signatureRotationDegrees))°").foregroundStyle(.secondary)
                                }
                                Slider(value: $signatureRotationDegrees, in: -30...30, step: 1)
                                    .accessibilityLabel("Signature rotation")
                                Button("Reset size and rotation") {
                                    signatureWidthRatio = 0.34
                                    signatureRotationDegrees = 0
                                }
                                .font(.footnote)
                            }
                            Button {
                                applyHandwrittenSignature()
                            } label: {
                                Label("Apply Signature and Prepare PDF", systemImage: "checkmark.seal")
                            }
                            .disabled(selectedHandwrittenStrokes.isEmpty)
                        }
                        Button("Cancel Signature Placement") {
                            isPlacingPDFSignature = false
                            hasSelectedSignaturePoint = false
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Button {
                    fillDocument()
                } label: {
                    Label("AutoFill Document", systemImage: "wand.and.stars")
                }
                .disabled(documentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    appendSignature()
                } label: {
                    Label("Insert Saved Signature", systemImage: "signature")
                }
                .disabled(savedSignature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if !autofillReviewItems.isEmpty {
                Section("Approve AutoFill fields") {
                    ForEach($autofillReviewItems) { $item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.title).font(.subheadline.weight(.semibold))
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(item.matchType)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text("\(autofillMatchPreviewCount(for: item, in: documentText)) possible match(es)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            TextField("Review or correct this value", text: $item.value)
                                .textInputAutocapitalization(item.id == "EMAIL" || item.id == "WEBSITE" ? .never : .words)
                                .keyboardType(
                                    item.id == "EMAIL" ? .emailAddress :
                                    item.id == "PHONE" ? .phonePad :
                                    item.id == "WEBSITE" ? .URL :
                                    item.id == "POSTAL_CODE" ? .numbersAndPunctuation : .default
                                )
                                .autocorrectionDisabled(item.id == "EMAIL" || item.id == "WEBSITE")
                            Toggle("Approve this field", isOn: $item.isApproved)
                                .disabled(item.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .font(.subheadline)
                            if let result = autofillApplicationResults[item.id] {
                                Text(result)
                                    .font(.caption)
                                    .foregroundStyle(result.hasPrefix("Filled") ? Color.green : Color.secondary)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    Button {
                        applyApprovedAutofillFields()
                    } label: {
                        Label("Apply Approved Fields", systemImage: "checkmark.circle.fill")
                    }
                    .disabled(!autofillReviewItems.contains(where: \.isApproved))
                    Text("Turn off any field you do not want inserted. Only approved fields are applied to the document draft. Values are suggestions from My Details or the current date; verify every result.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if !completedDocument.isEmpty {
                Section("Review completed document") {
                    TextEditor(text: $completedDocument)
                        .frame(minHeight: 220)
                    ShareLink(item: completedDocument) {
                        Label("Share Completed Text", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        UIPasteboard.general.string = completedDocument
                        statusMessage = "Completed document copied. Paste it into your document or form."
                    } label: {
                        Label("Copy Completed Document", systemImage: "doc.on.doc")
                    }
                }
            }

            if let statusMessage {
                Section { Text(statusMessage).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .sheet(isPresented: $isShowingCameraScanner) {
            CameraDocumentScanner { images in
                capturedScanImages = images
                capturedScanImage = images.first
                capturedScanPageCount = images.count
                createPDFAndAutofill(from: images)
            }
            .ignoresSafeArea()
        }
        .fileImporter(
            isPresented: $isImportingEditableDocument,
            allowedContentTypes: [UTType(filenameExtension: "docx") ?? .data, .rtf, .plainText],
            allowsMultipleSelection: false
        ) { result in
            importEditableDocument(result)
        }
        .fileImporter(isPresented: $isImportingPDF, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else {
                    pdfStatus = "No PDF was selected."
                    return
                }
                fillPDFForm(at: url)
            case .failure(let error):
                pdfStatus = "Could not open the selected PDF: \(error.localizedDescription)"
            }
        }
    }

    private var signatureScreen: some View {
        Form {
            Section("Typed signature") {
                TextField("Type your full signature name", text: $signatureInput)
                    .textInputAutocapitalization(.words)
                Picker("Signature style", selection: $signatureFont) {
                    ForEach(signatureFonts, id: \.0) { font in
                        Text(font.1).tag(font.0)
                    }
                }
                Text(signatureInput.isEmpty ? (savedSignature.isEmpty ? "Your signature preview" : savedSignature) : signatureInput)
                    .font(.custom(signatureFont, size: 34))
                    .frame(maxWidth: .infinity, minHeight: 76)
                    .padding(8)
                    .background(Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                Button {
                    let value = signatureInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !value.isEmpty else {
                        statusMessage = "Enter your name before saving a signature."
                        return
                    }
                    savedSignature = value
                    savedSignatureFont = signatureFont
                    UserDefaults(suiteName: "group.com.bhrservices.aismartkeyboard")?
                        .set(value, forKey: "keyboardSavedSignature")
                    statusMessage = "Typed signature saved and shared with the iPhone keyboard."
                } label: {
                    Label("Save Typed Signature", systemImage: "checkmark.circle")
                }
                Button {
                    UIPasteboard.general.string = savedSignature
                    statusMessage = "Signature copied. Paste it into a document or message."
                } label: {
                    Label("Copy Saved Signature", systemImage: "doc.on.doc")
                }
                .disabled(savedSignature.isEmpty)
                Button("Remove Saved Signature", role: .destructive) {
                    savedSignature = ""
                    signatureInput = ""
                    UserDefaults(suiteName: "group.com.bhrservices.aismartkeyboard")?
                        .removeObject(forKey: "keyboardSavedSignature")
                    statusMessage = "Saved signature removed from the app and keyboard."
                }
                .disabled(savedSignature.isEmpty)
            }

            Section("Draw a handwritten signature") {
                SignatureDrawingCanvas(strokes: $strokes, activeStroke: $activeStroke)
                    .frame(height: 170)
                    .background(Color.white)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3)))
                HStack {
                    Button("Undo") {
                        if !strokes.isEmpty { strokes.removeLast() }
                    }
                    .disabled(strokes.isEmpty)
                    Spacer()
                    Button("Clear") {
                        strokes.removeAll()
                        activeStroke.removeAll()
                    }
                    .foregroundStyle(.red)
                    Button("Clear Saved Drawing", role: .destructive) {
                        strokes.removeAll()
                        activeStroke.removeAll()
                        savedDrawingJSON = "[]"
                        statusMessage = "Saved drawing cleared from this app. The exported copy in Photos remains there until you delete it."
                    }
                }
                Button {
                    saveDrawingToPhotos()
                } label: {
                    Label("Save Drawing to Photos", systemImage: "square.and.arrow.down")
                }
                .disabled(strokes.isEmpty && activeStroke.isEmpty)
                if let exportedSignatureImage {
                    ShareLink(item: exportedSignatureImage, preview: SharePreview("Handwritten signature")) {
                        Label("Share Signature Image", systemImage: "square.and.arrow.up")
                    }
                }

                TextField("Name this signature profile", text: $signatureProfileName)
                    .textInputAutocapitalization(.words)
                Button {
                    saveNamedSignatureProfile()
                } label: {
                    Label("Save Named Signature Profile", systemImage: "person.crop.rectangle.badge.plus")
                }
                .disabled(strokes.isEmpty && activeStroke.isEmpty)

                if !signatureProfiles.isEmpty {
                    Picker("Saved signature", selection: $selectedSignatureProfileID) {
                        ForEach(signatureProfiles) { item in
                            Text(item.name).tag(item.id)
                        }
                    }
                    if let selected = signatureProfiles.first(where: { $0.id == selectedSignatureProfileID }) {
                        Text("Selected: \(selected.name)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button("Delete Selected Signature Profile", role: .destructive) {
                            deleteSelectedSignatureProfile()
                        }
                    }
                }

                Text("Named profiles stay on this iPhone and can be selected when placing a signature on a PDF. The legacy saved drawing is retained for compatibility. A drawn signature is an image, not a cryptographic or identity-verified digital signature. Review it before using it on a legal or financial document.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let statusMessage {
                Section { Text(statusMessage).font(.footnote).foregroundStyle(.secondary) }
            }
        }
    }

    private func profileField(
        _ title: String,
        value: Binding<String>,
        contentType: UITextContentType? = nil,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        TextField(title, text: value)
            .textContentType(contentType)
            .keyboardType(keyboard)
            .textInputAutocapitalization(keyboard == .emailAddress || keyboard == .URL ? .never : .words)
            .autocorrectionDisabled(keyboard == .emailAddress || keyboard == .URL)
    }

    private var hasProfileData: Bool {
        let values = [
            profile.fullName, profile.preferredName, profile.email, profile.phone,
            profile.addressLine1, profile.addressLine2, profile.city, profile.state,
            profile.postalCode, profile.company, profile.jobTitle, profile.website
        ]
        return values.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func loadSavedData() {
        profileJSON = LocalSecureStore.load(key: "document-autofill-profile") ?? ""
        if let data = profileJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(AutofillProfile.self, from: data) {
            profile = decoded
        }
        signatureInput = savedSignature
        signatureFont = savedSignatureFont
        if !savedSignature.isEmpty {
            UserDefaults(suiteName: "group.com.bhrservices.aismartkeyboard")?
                .set(savedSignature, forKey: "keyboardSavedSignature")
        }
        if let data = savedDrawingJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([SignatureStroke].self, from: data) {
            strokes = decoded
        }
        if let data = signatureProfilesJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([SavedSignatureProfile].self, from: data) {
            signatureProfiles = decoded
        }
        if let data = documentHistoryJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([SavedDocumentRecord].self, from: data) {
            documentHistory = decoded.filter { FileManager.default.fileExists(atPath: historyDirectory.appendingPathComponent($0.fileName).path) }
        }
        if signatureProfiles.isEmpty,
           let data = savedDrawingJSON.data(using: .utf8),
           let legacyStrokes = try? JSONDecoder().decode([SignatureStroke].self, from: data),
           !legacyStrokes.isEmpty {
            let legacyProfile = SavedSignatureProfile(id: UUID().uuidString, name: "My Signature", strokes: legacyStrokes)
            signatureProfiles = [legacyProfile]
            selectedSignatureProfileID = legacyProfile.id
            persistSignatureProfiles()
        } else if let first = signatureProfiles.first {
            selectedSignatureProfileID = first.id
        }
    }

    private var selectedHandwrittenStrokes: [SignatureStroke] {
        if !signatureProfiles.isEmpty {
            return signatureProfiles.first(where: { $0.id == selectedSignatureProfileID })?.strokes ?? []
        }
        if let data = savedDrawingJSON.data(using: .utf8),
           let legacy = try? JSONDecoder().decode([SignatureStroke].self, from: data) {
            return legacy
        }
        return []
    }

    private func persistSignatureProfiles() {
        guard let data = try? JSONEncoder().encode(signatureProfiles),
              let value = String(data: data, encoding: .utf8) else {
            statusMessage = "Could not save the signature profiles."
            return
        }
        signatureProfilesJSON = value
    }

    private func saveNamedSignatureProfile() {
        let name = signatureProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let allStrokes = strokes + (activeStroke.isEmpty ? [] : [SignatureStroke(points: activeStroke)])
        guard !name.isEmpty else {
            statusMessage = "Enter a name for this signature profile."
            return
        }
        guard !allStrokes.isEmpty else {
            statusMessage = "Draw a signature before saving a profile."
            return
        }
        if let existingIndex = signatureProfiles.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            signatureProfiles[existingIndex].strokes = allStrokes
            selectedSignatureProfileID = signatureProfiles[existingIndex].id
        } else {
            let item = SavedSignatureProfile(id: UUID().uuidString, name: name, strokes: allStrokes)
            signatureProfiles.append(item)
            selectedSignatureProfileID = item.id
        }
        if let data = try? JSONEncoder().encode(allStrokes),
           let value = String(data: data, encoding: .utf8) {
            savedDrawingJSON = value
        }
        persistSignatureProfiles()
        statusMessage = "Signature profile ‘\(name)’ saved on this iPhone and ready for PDF placement."
    }

    private func deleteSelectedSignatureProfile() {
        guard let index = signatureProfiles.firstIndex(where: { $0.id == selectedSignatureProfileID }) else { return }
        let removedName = signatureProfiles[index].name
        signatureProfiles.remove(at: index)
        selectedSignatureProfileID = signatureProfiles.first?.id ?? ""
        if let nextProfile = signatureProfiles.first,
           let data = try? JSONEncoder().encode(nextProfile.strokes),
           let value = String(data: data, encoding: .utf8) {
            savedDrawingJSON = value
        } else if signatureProfiles.isEmpty {
            savedDrawingJSON = "[]"
        }
        persistSignatureProfiles()
        statusMessage = "Deleted signature profile ‘\(removedName)’. Other saved profiles are unchanged."
    }

    private var filteredDocumentHistory: [SavedDocumentRecord] {
        let ordered = documentHistory.sorted { $0.modifiedAt > $1.modifiedAt }
        let query = documentHistorySearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return ordered }
        return ordered.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private var historyDirectory: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("DocumentHistory", isDirectory: true)
    }

    private func persistDocumentHistory() {
        guard let data = try? JSONEncoder().encode(documentHistory),
              let value = String(data: data, encoding: .utf8) else {
            pdfStatus = "Document history could not be saved."
            return
        }
        documentHistoryJSON = value
    }

    private func archiveOriginalPDFIfNeeded(at sourceURL: URL) -> Bool {
        let sourcePath = sourceURL.standardizedFileURL.path
        let historyPath = historyDirectory.standardizedFileURL.path
        if sourcePath.hasPrefix(historyPath + "/") { return true }

        do {
            try FileManager.default.createDirectory(at: historyDirectory, withIntermediateDirectories: true, attributes: nil)
            let originalTitle = sourceURL.deletingPathExtension().lastPathComponent + " - Original"
            let id = UUID().uuidString
            let fileName = "\(id).pdf"
            let destination = historyDirectory.appendingPathComponent(fileName)
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            documentHistory.insert(SavedDocumentRecord(id: id, title: originalTitle, fileName: fileName, modifiedAt: Date()), at: 0)
            let expired = documentHistory.dropFirst(100)
            for oldRecord in expired {
                try? FileManager.default.removeItem(at: historyDirectory.appendingPathComponent(oldRecord.fileName))
            }
            documentHistory = Array(documentHistory.prefix(100))
            persistDocumentHistory()
            return true
        } catch {
            return false
        }
    }

    private func archivePDF(at sourceURL: URL, title proposedTitle: String? = nil) {
        do {
            try FileManager.default.createDirectory(at: historyDirectory, withIntermediateDirectories: true, attributes: nil)
            let cleanTitle = (proposedTitle ?? documentName).trimmingCharacters(in: .whitespacesAndNewlines)
            let title = cleanTitle.isEmpty ? "Document \(Date.now.formatted(date: .numeric, time: .shortened))" : cleanTitle
            let id = UUID().uuidString
            let fileName = "\(id).pdf"
            let destination = historyDirectory.appendingPathComponent(fileName)
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            documentHistory.insert(SavedDocumentRecord(id: id, title: title, fileName: fileName, modifiedAt: Date()), at: 0)
            let expired = documentHistory.dropFirst(100)
            for oldRecord in expired {
                try? FileManager.default.removeItem(at: historyDirectory.appendingPathComponent(oldRecord.fileName))
            }
            documentHistory = Array(documentHistory.prefix(100))
            persistDocumentHistory()
            generatedPDFURL = destination
            documentName = title
            pdfStatus = "Saved ‘\(title)’ to Document History on this iPhone."
        } catch {
            pdfStatus = "The PDF was created, but could not be added to Document History: \(error.localizedDescription)"
        }
    }

    private func saveCurrentPDFToHistory() {
        guard let generatedPDFURL else { return }
        archivePDF(at: generatedPDFURL)
    }

    private func duplicateHistoryDocument(_ item: SavedDocumentRecord) {
        let sourceURL = historyDirectory.appendingPathComponent(item.fileName)
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            pdfStatus = "This saved PDF is missing, so it cannot be copied."
            return
        }
        do {
            try FileManager.default.createDirectory(at: historyDirectory, withIntermediateDirectories: true, attributes: nil)
            let id = UUID().uuidString
            let fileName = "\(id).pdf"
            let destinationURL = historyDirectory.appendingPathComponent(fileName)
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            let copyTitle = item.title + " - Copy"
            documentHistory.insert(
                SavedDocumentRecord(id: id, title: copyTitle, fileName: fileName, modifiedAt: Date()),
                at: 0
            )
            let expired = documentHistory.dropFirst(100)
            for oldRecord in expired {
                try? FileManager.default.removeItem(at: historyDirectory.appendingPathComponent(oldRecord.fileName))
            }
            documentHistory = Array(documentHistory.prefix(100))
            persistDocumentHistory()
            pdfStatus = "Created ‘\(copyTitle)’ in Document History."
        } catch {
            pdfStatus = "Could not copy this PDF: \(error.localizedDescription)"
        }
    }

    private func renameHistoryDocument() {
        let newTitle = historyDocumentRenameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newTitle.isEmpty,
              let id = historyDocumentToRenameID,
              let index = documentHistory.firstIndex(where: { $0.id == id }) else {
            pdfStatus = "Enter a document name before saving."
            return
        }
        documentHistory[index].title = newTitle
        documentHistory[index].modifiedAt = Date()
        persistDocumentHistory()
        if generatedPDFURL?.lastPathComponent == documentHistory[index].fileName {
            documentName = newTitle
        }
        pdfStatus = "Document renamed to ‘\(newTitle)’."
        historyDocumentToRenameID = nil
    }

    private func reopenDocument(_ item: SavedDocumentRecord) {
        let url = historyDirectory.appendingPathComponent(item.fileName)
        guard FileManager.default.fileExists(atPath: url.path) else {
            pdfStatus = "This saved document file is missing. Remove its history entry and import the PDF again."
            return
        }
        generatedPDFURL = url
        documentName = item.title
        pdfStatus = "Reopened ‘\(item.title)’. You can review it, add stamps or signatures, and share it."
    }

    private func deleteDocument(_ item: SavedDocumentRecord) {
        let url = historyDirectory.appendingPathComponent(item.fileName)
        try? FileManager.default.removeItem(at: url)
        documentHistory.removeAll { $0.id == item.id }
        persistDocumentHistory()
        pdfStatus = "Deleted ‘\(item.title)’ from this iPhone’s document history."
    }

    private func saveProfile() {
        guard let data = try? JSONEncoder().encode(profile),
              let value = String(data: data, encoding: .utf8) else {
            statusMessage = "Could not save your details."
            return
        }
        guard LocalSecureStore.save(value, key: "document-autofill-profile") else {
            statusMessage = "iPhone Keychain could not save your details. Try again."
            return
        }
        profileJSON = value
        statusMessage = "Your details are saved securely in this iPhone's Keychain."
    }

    private func extractScannedTextIntoEditor() {
        guard !capturedScanImages.isEmpty else { editableDocumentStatus = "Scan one or more pages first."; return }
        let pagesToProcess = Array(capturedScanImages.prefix(30))
        var pageTexts: [String] = []
        var pagesWithReadableText = 0
        var lowConfidenceLinesSkipped = 0
        for (index, image) in pagesToProcess.enumerated() {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.minimumTextHeight = 0.004
            guard let cgImage = image.cgImage else {
                editableDocumentStatus = "Page \(index + 1) could not be converted for text recognition."
                return
            }
            do {
                try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
                let observations = (request.results ?? []).sorted {
                    if abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.012 {
                        return $0.boundingBox.midY > $1.boundingBox.midY
                    }
                    return $0.boundingBox.minX < $1.boundingBox.minX
                }
                var lines: [String] = []
                for observation in observations {
                    guard let candidate = observation.topCandidates(1).first else { continue }
                    guard observation.confidence >= 0.35 else {
                        lowConfidenceLinesSkipped += 1
                        continue
                    }
                    let line = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !line.isEmpty { lines.append(line) }
                }
                let pageText = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !pageText.isEmpty {
                    pageTexts.append("Page \(index + 1)\n\(pageText)")
                    pagesWithReadableText += 1
                }
            } catch {
                editableDocumentStatus = "OCR could not read page \(index + 1): \(error.localizedDescription)"
                return
            }
        }
        let extracted = pageTexts.joined(separator: "\n\n")
        guard !extracted.isEmpty else {
            editableDocumentStatus = "No readable text passed the OCR confidence check. Try rescanning with better lighting, less glare, and a sharper image."
            return
        }
        documentText = extracted
        completedDocument = ""
        importedDocumentName = "Scanned-Document"
        exportedWordDocumentURL = nil
        var resultMessage = "Extracted readable text from \(pagesWithReadableText) of \(pagesToProcess.count) scanned page(s). Review and correct the text before exporting."
        if lowConfidenceLinesSkipped > 0 {
            resultMessage += " Ignored \(lowConfidenceLinesSkipped) low-confidence text line(s) to reduce OCR mistakes."
        }
        if capturedScanImages.count > pagesToProcess.count {
            resultMessage += " Only the first 30 pages were processed."
        }
        editableDocumentStatus = resultMessage
        activeTab = "AutoFill"
    }
    private func importEditableDocument(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            editableDocumentStatus = "Could not import the document: \(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { editableDocumentStatus = "No document was selected."; return }
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
            do {
                let ext = url.pathExtension.lowercased()
                let importedText: String
                switch ext {
                case "docx": importedText = try extractTextFromDOCX(at: url)
                case "rtf":
                    let data = try Data(contentsOf: url)
                    importedText = try NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil).string
                case "txt", "text": importedText = try String(contentsOf: url, encoding: .utf8)
                default: throw NSError(domain: "DocumentImport", code: 1, userInfo: [NSLocalizedDescriptionKey: "Choose a DOCX, RTF, or TXT file."])
                }
                guard !importedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw NSError(domain: "DocumentImport", code: 2, userInfo: [NSLocalizedDescriptionKey: "The selected document contains no readable text."]) }
                documentText = importedText
                completedDocument = ""
                importedDocumentName = url.deletingPathExtension().lastPathComponent
                exportedWordDocumentURL = nil
                editableDocumentStatus = "Imported \(url.lastPathComponent). Edit the text above, then export a new Word file."
            } catch { editableDocumentStatus = "Import failed: \(error.localizedDescription)" }
        }
    }

    private func extractTextFromDOCX(at url: URL) throws -> String {
        guard let archive = Archive(url: url, accessMode: .read), let entry = archive["word/document.xml"] else {
            throw NSError(domain: "DOCXImport", code: 3, userInfo: [NSLocalizedDescriptionKey: "This file is not a readable DOCX document."])
        }
        let xmlURL = FileManager.default.temporaryDirectory.appendingPathComponent("docx-\(UUID().uuidString).xml")
        defer { try? FileManager.default.removeItem(at: xmlURL) }
        try archive.extract(entry, to: xmlURL)
        guard let parser = XMLParser(contentsOf: xmlURL) else { throw NSError(domain: "DOCXImport", code: 4, userInfo: [NSLocalizedDescriptionKey: "Could not read the Word document text."]) }
        let extractor = DOCXTextExtractor()
        parser.delegate = extractor
        guard parser.parse(), !extractor.text.isEmpty else { throw parser.parserError ?? NSError(domain: "DOCXImport", code: 5, userInfo: [NSLocalizedDescriptionKey: "Could not extract text from this Word document."]) }
        return extractor.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func exportEditedWordDocument() {
        guard !documentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        do {
            let base = (importedDocumentName.isEmpty ? "Edited-Document" : importedDocumentName).replacingOccurrences(of: "/", with: "-")
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(base)-Edited-\(UUID().uuidString.prefix(8)).docx")
            try createDOCXDocument(from: documentText, at: url)
            exportedWordDocumentURL = url
            editableDocumentStatus = "Created \(url.lastPathComponent). Review it before sharing."
        } catch { editableDocumentStatus = "Word export failed: \(error.localizedDescription)" }
    }

    private func createDOCXDocument(from text: String, at url: URL) throws {
        guard let archive = Archive(url: url, accessMode: .create) else {
            throw NSError(domain: "DOCXExport", code: 6, userInfo: [
                NSLocalizedDescriptionKey: "Could not create a Word document archive."
            ])
        }

        let paragraphs = text.components(separatedBy: .newlines).map { line in
            "<w:p><w:r><w:t xml:space=\"preserve\">\(xmlEscaped(line))</w:t></w:r></w:p>"
        }.joined()

        let contentTypes = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
          <Default Extension="xml" ContentType="application/xml"/>
          <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
        </Types>
        """
        let relationships = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
        </Relationships>
        """
        let documentXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
          <w:body>
            \(paragraphs)
            <w:sectPr>
              <w:pgSz w:w="12240" w:h="15840"/>
              <w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>
            </w:sectPr>
          </w:body>
        </w:document>
        """

        let files: [(String, String)] = [
            ("[Content_Types].xml", contentTypes),
            ("_rels/.rels", relationships),
            ("word/document.xml", documentXML)
        ]

        for (path, content) in files {
            let data = Data(content.utf8)
            try archive.addEntry(
                with: path,
                type: .file,
                uncompressedSize: Int64(data.count),
                provider: { position, size in
                    let lower = Int(position)
                    let upper = min(lower + size, data.count)
                    guard lower <= upper else { return Data() }
                    return data.subdata(in: lower..<upper)
                }
            )
        }
    }

    private func xmlEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    private func fillDocument() {
        if hasProfileData { saveProfile() }
        let today = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
        let nameParts = profile.fullName.split(whereSeparator: { $0.isWhitespace })
        let firstName = nameParts.first.map(String.init) ?? ""
        let lastName = nameParts.last.map(String.init).flatMap { nameParts.count > 1 ? $0 : nil } ?? ""
        let proposals: [(String, String, String, String)] = [
            ("FULL_NAME", "Full legal name", profile.fullName, "Saved profile"),
            ("FIRST_NAME", "First / given name", firstName, "Derived from saved full name"),
            ("LAST_NAME", "Last / family name", lastName, "Derived from saved full name"),
            ("PREFERRED_NAME", "Preferred name", profile.preferredName, "Saved profile"),
            ("EMAIL", "Email", profile.email, "Saved profile"),
            ("PHONE", "Phone", profile.phone, "Saved profile"),
            ("ADDRESS_LINE_1", "Street address", profile.addressLine1, "Saved profile"),
            ("ADDRESS_LINE_2", "Apartment / unit", profile.addressLine2, "Saved profile"),
            ("CITY", "City", profile.city, "Saved profile"),
            ("STATE", "State", profile.state, "Saved profile"),
            ("POSTAL_CODE", "ZIP / postal code", profile.postalCode, "Saved profile"),
            ("COMPANY", "Company", profile.company, "Saved profile"),
            ("JOB_TITLE", "Job title", profile.jobTitle, "Saved profile"),
            ("WEBSITE", "Website", profile.website, "Saved profile"),
            ("DATE", "Date", today, "Current date"),
            ("SIGNATURE", "Signature text", savedSignature, "Saved signature")
        ]
        autofillReviewItems = proposals.compactMap { proposal in
            let (key, title, value, source) = proposal
            guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return AutofillReviewItem(id: key, title: title, value: value, matchType: source, isApproved: true)
        }
        completedDocument = ""
        autofillApplicationResults = [:]
        statusMessage = "Review each proposed value, turn off anything you do not approve, then tap Apply Approved Fields. Only exact blank fields and explicit tokens will be filled."
    }



    private func autofillMatchPreviewCount(for item: AutofillReviewItem, in text: String) -> Int {
        let token = "{{\(item.id)}}"
        var count = max(text.components(separatedBy: token).count - 1, 0)
        if item.id == "DATE" {
            count += max(text.components(separatedBy: "{{TODAY}}").count - 1, 0)
        }

        let labels: [String: String] = [
            "FULL_NAME": "full\\s+legal\\s+name|full\\s+name|applicant\\s+name|legal\\s+name|name",
            "FIRST_NAME": "(?:applicant\\s+)?(?:first|given)\\s+name|forename",
            "LAST_NAME": "(?:applicant\\s+)?(?:last|family)\\s+name|surname",
            "PREFERRED_NAME": "preferred\\s+name",
            "EMAIL": "e-?mail(?:\\s+address)?",
            "PHONE": "phone(?:\\s+(?:number|no\\.?))?|telephone(?:\\s+number)?|mobile(?:\\s+(?:phone|number))?|cell(?:\\s+(?:phone|number))?|contact\\s+number|daytime\\s+phone|primary\\s+phone",
            "ADDRESS_LINE_1": "street\\s+address|mailing\\s+address|residential\\s+address|home\\s+address|address(?:\\s+line\\s+1)?",
            "ADDRESS_LINE_2": "apartment(?:\\s+(?:number|no\\.?))?|apt\\.?|unit(?:\\s+number)?|suite(?:\\s+number)?|address\\s+line\\s+2",
            "CITY": "city|town|municipality",
            "STATE": "state|province",
            "POSTAL_CODE": "zip(?:\\s+code)?|postal\\s+code|postcode",
            "COMPANY": "company(?:\\s+name)?|business(?:\\s+name)?|employer(?:\\s+name)?|organization|workplace",
            "JOB_TITLE": "job\\s+title|position(?:\\s+held)?|occupation",
            "WEBSITE": "website|web\\s+site|url",
            "DATE": "date\\s+of\\s+application|application\\s+date|date\\s+signed|signed\\s+date|date\\s+completed|current\\s+date|date",
            "SIGNATURE": "applicant\\s+signature|signer\\s+signature|signature"
        ]
        guard let label = labels[item.id] else { return count }
        let pattern = #"(?im)^([ \t]*(?:\#(label))[ \t]*(?::|-|–)[ \t]*)(?:_{2,}|\.{3,}|\[blank\]|\[\s*\]|[ \t]*)$"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            count += regex.numberOfMatches(in: text, range: range)
        }
        return count
    }

    private func applyApprovedAutofillFields() {
        var output = documentText
        var results: [String: String] = [:]
        var totalFilled = 0
        var unmatched = 0

        let approved = autofillReviewItems.filter {
            $0.isApproved && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        // Match a complete label line only when its value area is blank.
        let labelPatterns: [String: String] = [
            "FULL_NAME": "full\\s+legal\\s+name|full\\s+name|applicant\\s+name|legal\\s+name|name",
            "FIRST_NAME": "(?:applicant\\s+)?(?:first|given)\\s+name|forename",
            "LAST_NAME": "(?:applicant\\s+)?(?:last|family)\\s+name|surname",
            "PREFERRED_NAME": "preferred\\s+name",
            "EMAIL": "e-?mail(?:\\s+address)?",
            "PHONE": "phone(?:\\s+(?:number|no\\.?))?|telephone(?:\\s+number)?|mobile(?:\\s+(?:phone|number))?|cell(?:\\s+(?:phone|number))?|contact\\s+number|daytime\\s+phone|primary\\s+phone",
            "ADDRESS_LINE_1": "street\\s+address|mailing\\s+address|residential\\s+address|home\\s+address|address(?:\\s+line\\s+1)?",
            "ADDRESS_LINE_2": "apartment(?:\\s+(?:number|no\\.?))?|apt\\.?|unit(?:\\s+number)?|suite(?:\\s+number)?|address\\s+line\\s+2",
            "CITY": "city|town|municipality",
            "STATE": "state|province",
            "POSTAL_CODE": "zip(?:\\s+code)?|postal\\s+code|postcode",
            "COMPANY": "company(?:\\s+name)?|business(?:\\s+name)?|employer(?:\\s+name)?|organization|workplace",
            "JOB_TITLE": "job\\s+title|position(?:\\s+held)?|occupation",
            "WEBSITE": "website|web\\s+site|url",
            "DATE": "date\\s+of\\s+application|application\\s+date|date\\s+signed|signed\\s+date|date\\s+completed|current\\s+date|date",
            "SIGNATURE": "applicant\\s+signature|signer\\s+signature|signature"
        ]

        for item in approved {
            var insertedForItem = 0
            let token = "{{\(item.id)}}"
            let tokenCount = max(output.components(separatedBy: token).count - 1, 0)
            if tokenCount > 0 {
                output = output.replacingOccurrences(of: token, with: item.value)
                insertedForItem += tokenCount
            }
            if item.id == "DATE" {
                let todayTokenCount = max(output.components(separatedBy: "{{TODAY}}").count - 1, 0)
                if todayTokenCount > 0 {
                    output = output.replacingOccurrences(of: "{{TODAY}}", with: item.value)
                    insertedForItem += todayTokenCount
                }
            }

            if let label = labelPatterns[item.id] {
                let pattern = #"(?im)^([ \t]*(?:\#(label))[ \t]*(?::|-|–)[ \t]*)(?:_{2,}|\.{3,}|\[blank\]|\[\s*\]|[ \t]*)$"#
                if let regex = try? NSRegularExpression(pattern: pattern) {
                    let range = NSRange(output.startIndex..<output.endIndex, in: output)
                    let matches = regex.numberOfMatches(in: output, range: range)
                    if matches > 0 {
                        output = regex.stringByReplacingMatches(
                            in: output,
                            range: range,
                            withTemplate: "$1\(NSRegularExpression.escapedTemplate(for: item.value))"
                        )
                        insertedForItem += matches
                    }
                }
            }

            if insertedForItem > 0 {
                results[item.id] = "Filled: \(insertedForItem) match(es)"
                totalFilled += insertedForItem
            } else {
                results[item.id] = "No matching blank field or token found — nothing inserted"
                unmatched += 1
            }
        }

        autofillApplicationResults = results
        completedDocument = output
        statusMessage = "Filled \(totalFilled) field occurrence(s). \(unmatched) approved value(s) had no exact blank-field or token match. Review every result before sharing or submitting."
    }

    private func createPDFAndAutofill(from images: [UIImage]) {
        guard hasProfileData else {
            pdfStatus = "Add and save your details under My Details before scanning a form."
            return
        }
        guard !images.isEmpty else {
            pdfStatus = "No document pages were captured."
            return
        }
        saveProfile()
        pdfStatus = "Preparing \(images.count) scanned page(s) for on-device AutoFill…"

        let pageSize = CGSize(width: 1800, height: 2400)
        let pageRect = CGRect(origin: .zero, size: pageSize)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let pdfData = renderer.pdfData { context in
            for image in images.prefix(30) {
                context.beginPage()
                let scale = min(pageSize.width / max(image.size.width, 1), pageSize.height / max(image.size.height, 1))
                let fittedSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                let imageRect = CGRect(
                    x: (pageSize.width - fittedSize.width) / 2,
                    y: (pageSize.height - fittedSize.height) / 2,
                    width: fittedSize.width,
                    height: fittedSize.height
                )
                image.draw(in: imageRect)
            }
        }
        let scanURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Camera-Scan-\(UUID().uuidString).pdf")
        do {
            try pdfData.write(to: scanURL, options: .atomic)
            fillPDFForm(at: scanURL)
        } catch {
            pdfStatus = "The camera pages were captured, but their PDF could not be created: \(error.localizedDescription)"
        }
    }

    private func fillPDFForm(at sourceURL: URL) {
        if hasProfileData { saveProfile() }
        generatedPDFURL = nil
        pdfStatus = "Reading PDF form fields…"
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }

        guard let pdf = PDFDocument(url: sourceURL) else {
            pdfStatus = "This PDF could not be opened. Try another PDF file."
            return
        }
        let originalArchived = archiveOriginalPDFIfNeeded(at: sourceURL)
        guard originalArchived else {
            pdfStatus = "AutoFill stopped because the untouched original PDF could not be safely copied to Document History. Check available iPhone storage and try again. Your selected source PDF was not modified."
            return
        }

        let todayFormatter = DateFormatter()
        todayFormatter.dateStyle = .short
        todayFormatter.timeStyle = .none
        let today = todayFormatter.string(from: Date())
        let nameParts = profile.fullName.split(whereSeparator: { $0.isWhitespace })
        let firstName = nameParts.first.map(String.init) ?? ""
        let lastName = nameParts.last.map(String.init).flatMap { nameParts.count > 1 ? $0 : nil } ?? ""
        let values: [String: String] = [
            "fullname": profile.fullName, "name": profile.fullName,
            "applicantname": profile.fullName, "legalname": profile.fullName,
            "preferredname": profile.preferredName,
            "firstname": firstName, "givenname": firstName,
            "lastname": lastName, "surname": lastName, "familyname": lastName,
            "email": profile.email, "emailaddress": profile.email, "emailid": profile.email,
            "phone": profile.phone, "phonenumber": profile.phone, "phoneno": profile.phone,
            "telephone": profile.phone, "telephonenumber": profile.phone, "tel": profile.phone,
            "mobile": profile.phone, "mobilenumber": profile.phone, "mobilephone": profile.phone,
            "cell": profile.phone, "cellphone": profile.phone, "cellnumber": profile.phone,
            "homephone": profile.phone, "workphone": profile.phone,
            "daytimephone": profile.phone, "primaryphone": profile.phone, "contactnumber": profile.phone,
            "address": profile.addressLine1, "street": profile.addressLine1,
            "streetaddress": profile.addressLine1, "mailingaddress": profile.addressLine1,
            "residentialaddress": profile.addressLine1, "homeaddress": profile.addressLine1,
            "addressline1": profile.addressLine1, "address1": profile.addressLine1,
            "addressline2": profile.addressLine2, "address2": profile.addressLine2,
            "apartment": profile.addressLine2, "apartmentnumber": profile.addressLine2,
            "apt": profile.addressLine2, "unit": profile.addressLine2, "unitnumber": profile.addressLine2,
            "suite": profile.addressLine2, "suitenumber": profile.addressLine2,
            "city": profile.city, "town": profile.city, "municipality": profile.city,
            "state": profile.state, "province": profile.state, "stateorprovince": profile.state,
            "zip": profile.postalCode, "zipcode": profile.postalCode,
            "postalcode": profile.postalCode, "postcode": profile.postalCode,
            "company": profile.company, "companyname": profile.company, "business": profile.company,
            "businessname": profile.company, "employer": profile.company, "employername": profile.company,
            "organization": profile.company, "workplace": profile.company,
            "jobtitle": profile.jobTitle, "position": profile.jobTitle,
            "positionheld": profile.jobTitle, "occupation": profile.jobTitle,
            "website": profile.website, "web": profile.website, "url": profile.website,
            "signature": savedSignature, "signername": savedSignature,
            "applicantsignature": savedSignature,
            "date": today, "today": today, "currentdate": today,
            "applicationdate": today, "dateofapplication": today,
            "datecompleted": today, "datesigned": today,
            "signeddate": today, "signaturedate": today
        ]

        var filledCount = 0
        var checkboxReviewCount = 0
        var existingValueSkippedCount = 0
        for pageIndex in 0..<pdf.pageCount {
            guard let page = pdf.page(at: pageIndex) else { continue }
            for annotation in page.annotations where annotation.widgetFieldType != nil {
                if annotation.widgetFieldType == .button {
                    // Keep checkbox/radio answers untouched; they require the user's decision.
                    checkboxReviewCount += 1
                    continue
                }
                guard annotation.widgetFieldType == .text,
                      let fieldName = annotation.fieldName else { continue }
                let normalized = fieldName.lowercased().filter { $0.isLetter || $0.isNumber }
                guard let value = values[normalized], !value.isEmpty else { continue }
                let existingValue = (annotation.widgetStringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard existingValue.isEmpty else {
                    existingValueSkippedCount += 1
                    continue
                }
                annotation.widgetStringValue = value
                filledCount += 1
            }
        }

        if filledCount == 0 {
            do {
                filledCount = try ocrAndFillPDF(pdf: pdf, values: values)
            } catch {
                pdfStatus = "The PDF could not be analyzed with on-device text recognition: \(error.localizedDescription)"
                return
            }
        }

        guard filledCount > 0 || checkboxReviewCount > 0 || existingValueSkippedCount > 0 else {
            let originalNote = originalArchived ? " The untouched original was saved in Document History." : " The original could not be copied to Document History."
            pdfStatus = "No supported blank fields were detected. Try a clearer scan with labels such as Full Name, Email, Phone, Address, City, State, ZIP, Company, Job Title, Date, or Signature." + originalNote
            return
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("AutoFilled-\(UUID().uuidString).pdf")
        guard pdf.write(to: outputURL) else {
            pdfStatus = "The PDF fields were matched, but the completed PDF could not be saved."
            return
        }
        generatedPDFURL = outputURL
        documentName = sourceURL.deletingPathExtension().lastPathComponent + " - AutoFilled"
        archivePDF(at: outputURL, title: documentName)
        var reviewNote = originalArchived
            ? " The untouched original is also saved in Document History."
            : " Warning: the untouched original could not be copied to Document History."
        if checkboxReviewCount > 0 {
            reviewNote += " \(checkboxReviewCount) checkbox/radio field(s) were left unchanged for you to review and select."
        }
        if existingValueSkippedCount > 0 {
            reviewNote += " \(existingValueSkippedCount) field(s) already contained answers and were preserved."
        }
        pdfStatus = "Prepared \(filledCount) blank field(s) using interactive fields and/or on-device OCR overlays.\(reviewNote) Review every field before signing or submitting."
    }

    private func applyPDFTextStamp() {
        let text = pdfTextStamp.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty,
              hasSelectedSignaturePoint,
              let sourceURL = generatedPDFURL,
              let document = PDFDocument(url: sourceURL),
              selectedSignaturePage >= 0,
              selectedSignaturePage < document.pageCount,
              let selectedPage = document.page(at: selectedSignaturePage) else {
            pdfStatus = "Enter the date or initials and select a position on the PDF."
            return
        }

        let pageBounds = selectedPage.bounds(for: .mediaBox)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageBounds.size))
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Document-Stamped-\(UUID().uuidString).pdf")
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: CGFloat(textStampFontSize), weight: .medium),
            .foregroundColor: UIColor.black
        ]
        let textSize = (text as NSString).size(withAttributes: attributes)
        let center = CGPoint(
            x: selectedSignaturePoint.x * pageBounds.width,
            y: (1 - selectedSignaturePoint.y) * pageBounds.height
        )
        let textRect = CGRect(
            x: min(max(center.x - textSize.width / 2, 0), max(pageBounds.width - textSize.width, 0)),
            y: min(max(center.y - textSize.height / 2, 0), max(pageBounds.height - textSize.height, 0)),
            width: textSize.width,
            height: textSize.height
        )

        let data = renderer.pdfData { context in
            for pageIndex in 0..<document.pageCount {
                guard let page = document.page(at: pageIndex) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                context.beginPage(withBounds: CGRect(origin: .zero, size: bounds.size), pageInfo: [:])
                page.draw(with: .mediaBox, to: context.cgContext)
                if pageIndex == selectedSignaturePage {
                    text.draw(in: textRect, withAttributes: attributes)
                }
            }
        }

        do {
            try data.write(to: outputURL, options: .atomic)
            archivePDF(at: outputURL, title: documentName.isEmpty ? "PDF with Text Stamp" : documentName)
            isPlacingTextStamp = false
            hasSelectedSignaturePoint = false
            pdfStatus = "Text stamp added to page \(selectedSignaturePage + 1). Review the PDF before sharing."
        } catch {
            pdfStatus = "The text stamp could not be saved: \(error.localizedDescription)"
        }
    }

    private func applyHandwrittenSignature() {
        let savedStrokes = selectedHandwrittenStrokes
        guard hasSelectedSignaturePoint,
              !savedStrokes.isEmpty,
              let sourceURL = generatedPDFURL,
              let document = PDFDocument(url: sourceURL),
              selectedSignaturePage >= 0,
              selectedSignaturePage < document.pageCount,
              let page = document.page(at: selectedSignaturePage) else {
            pdfStatus = "Draw and save a handwritten signature first, then select a PDF position."
            return
        }

        let signatureView = SignatureImageView(strokes: savedStrokes)
            .frame(width: 900, height: 510)
        let imageRenderer = ImageRenderer(content: signatureView)
        imageRenderer.scale = 2
        guard let signatureImage = imageRenderer.uiImage else {
            pdfStatus = "The saved handwritten signature image could not be prepared."
            return
        }

        let pageBounds = page.bounds(for: .mediaBox)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageBounds.size))
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Signed-Review-\(UUID().uuidString).pdf")
        let signatureWidth = pageBounds.width * signatureWidthRatio
        let signatureHeight = signatureWidth * (signatureImage.size.height / max(signatureImage.size.width, 1))
        let centerX = selectedSignaturePoint.x * pageBounds.width
        let centerY = selectedSignaturePoint.y * pageBounds.height
        let signatureRect = CGRect(
            x: min(max(centerX - signatureWidth / 2, 0), max(pageBounds.width - signatureWidth, 0)),
            y: min(max(centerY - signatureHeight / 2, 0), max(pageBounds.height - signatureHeight, 0)),
            width: signatureWidth,
            height: signatureHeight
        )

        let outputData = renderer.pdfData { context in
            for pageIndex in 0..<document.pageCount {
                guard let currentPage = document.page(at: pageIndex) else { continue }
                let bounds = currentPage.bounds(for: .mediaBox)
                context.beginPage(withBounds: CGRect(origin: .zero, size: bounds.size), pageInfo: [:])
                currentPage.draw(with: .mediaBox, to: context.cgContext)
                if pageIndex == selectedSignaturePage {
                    let signatureContext = context.cgContext
                    signatureContext.saveGState()
                    signatureContext.translateBy(x: signatureRect.midX, y: signatureRect.midY)
                    signatureContext.rotate(by: CGFloat(signatureRotationDegrees * .pi / 180))
                    signatureImage.draw(in: CGRect(x: -signatureRect.width / 2, y: -signatureRect.height / 2, width: signatureRect.width, height: signatureRect.height))
                    signatureContext.restoreGState()
                }
            }
        }

        do {
            try outputData.write(to: outputURL, options: .atomic)
            archivePDF(at: outputURL, title: documentName.isEmpty ? "PDF with Signature" : documentName)
            isPlacingPDFSignature = false
            hasSelectedSignaturePoint = false
            pdfStatus = "Handwritten signature placed on page \(selectedSignaturePage + 1). Review the exported PDF carefully before sharing. This is not a cryptographic or identity-verified digital signature."
        } catch {
            pdfStatus = "The signature was positioned, but the PDF could not be saved: \(error.localizedDescription)"
        }
    }

    private func ocrAndFillPDF(pdf: PDFDocument, values: [String: String]) throws -> Int {
        var inserted = 0
        let maximumPages = min(pdf.pageCount, 30)
        for pageIndex in 0..<maximumPages {
            guard let page = pdf.page(at: pageIndex) else { continue }
            let pageBounds = page.bounds(for: .mediaBox)
            let thumbnail = page.thumbnail(of: CGSize(width: 1800, height: 2400), for: .mediaBox)
            guard let cgImage = thumbnail.cgImage else { continue }
            var insertedKeysOnPage = Set<String>()
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            request.minimumTextHeight = 0.006
            try VNImageRequestHandler(cgImage: cgImage).perform([request])
            let observations = (request.results ?? []).sorted {
                if abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.012 {
                    return $0.boundingBox.midY > $1.boundingBox.midY
                }
                return $0.boundingBox.minX < $1.boundingBox.minX
            }
            for observationIndex in observations.indices {
                let observation = observations[observationIndex]
                guard observation.confidence >= 0.55,
                      let candidate = observation.topCandidates(1).first else { continue }
                guard let key = ocrFieldKey(in: candidate.string),
                      insertedKeysOnPage.insert(key).inserted,
                      let value = values[key], !value.isEmpty else { continue }

                // Some forms put the blank writing line beneath its label instead of beside it.
                // Only move the overlay down when OCR clearly recognizes a blank marker below.
                var targetBox = observation.boundingBox
                if observationIndex + 1 < observations.count {
                    let nextObservation = observations[observationIndex + 1]
                    if let nextCandidate = nextObservation.topCandidates(1).first,
                       isOCRBlankMarker(nextCandidate.string) {
                        let verticalGap = observation.boundingBox.minY - nextObservation.boundingBox.maxY
                        let similarLeftEdge = abs(observation.boundingBox.minX - nextObservation.boundingBox.minX) < 0.10
                        if verticalGap >= 0 && verticalGap < 0.075 && similarLeftEdge {
                            targetBox = nextObservation.boundingBox
                        }
                    }
                }

                let pageX = pageBounds.minX + targetBox.minX * pageBounds.width
                let pageY = pageBounds.minY + targetBox.minY * pageBounds.height
                let textHeight = max(targetBox.height * pageBounds.height * 1.25, 12)
                let labelWidth = targetBox.width * pageBounds.width
                let remainingWidth = pageBounds.maxX - (pageX + labelWidth) - 8
                let width = min(max(remainingWidth, pageBounds.width * 0.22), pageBounds.width * 0.58)
                let preferredX = pageX + labelWidth + 6
                let fallbackX = pageX + pageBounds.width * 0.34
                let x = remainingWidth >= pageBounds.width * 0.16 ? preferredX : fallbackX
                let safeX = min(max(x, pageBounds.minX + 4), pageBounds.maxX - width - 4)
                let safeY = min(max(pageY - textHeight * 0.12, pageBounds.minY + 3), pageBounds.maxY - textHeight - 3)
                let annotation = PDFAnnotation(bounds: CGRect(x: safeX, y: safeY, width: width, height: textHeight), forType: .freeText, withProperties: nil)
                annotation.contents = value
                annotation.font = .systemFont(ofSize: max(9, textHeight * 0.68))
                annotation.fontColor = .black
                annotation.color = .clear
                annotation.alignment = .left
                page.addAnnotation(annotation)
                inserted += 1
            }
        }
        return inserted
    }

    private func isOCRBlankMarker(_ text: String) -> Bool {
        let compact = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !compact.isEmpty else { return false }
        let allowed = CharacterSet(charactersIn: "_.-–—•· ")
        return compact.unicodeScalars.allSatisfy { allowed.contains($0) } &&
            compact.filter { $0 == "_" || $0 == "." || $0 == "•" || $0 == "·" }.count >= 2
    }

    private func ocrFieldKey(in text: String) -> String? {
        let value = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns: [(String, String)] = [
            ("fullname", "^\\s*(full\\s+(legal\\s+)?name|applicant\\s+name|legal\\s+name)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,}|\\[.*\\])?\\s*$"),
            ("firstname", "^\\s*((applicant\\s+)?(first|given)\\s+name|forename)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("lastname", "^\\s*((applicant\\s+)?(last|family)\\s+name|surname)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("preferredname", "^\\s*preferred\\s+name\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("email", "^\\s*(e-?mail(\\s+address)?|email\\s+id)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("phone", "^\\s*(phone(\\s+(number|no\\.?))?|telephone(\\s+number)?|tel|mobile(\\s+(phone|number))?|cell(\\s+(phone|number))?|home\\s+phone|work\\s+phone|daytime\\s+phone|primary\\s+phone|contact\\s+number)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("address", "^\\s*(street\\s+address|mailing\\s+address|residential\\s+address|home\\s+address|street|address(\\s+line\\s+1)?|address\\s+1)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("addressline2", "^\\s*(apartment(\\s+(number|no\\.?))?|apt\\.?|unit(\\s+number)?|suite(\\s+number)?|address\\s+line\\s+2)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("city", "^\\s*(city|town|municipality)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("state", "^\\s*(state|province)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("zip", "^\\s*(zip(\\s+code)?|postal\\s+code|postcode)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("company", "^\\s*(company(\\s+name)?|business(\\s+name)?|employer(\\s+name)?|organization|workplace)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("jobtitle", "^\\s*(job\\s+title|position(\\s+held)?|occupation)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("website", "^\\s*(website|web\\s+site|url)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("date", "^\\s*(date|date\\s+signed|signed\\s+date|today.?s\\s+date|application\\s+date|date\\s+of\\s+application|date\\s+completed|current\\s+date)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$"),
            ("signature", "^\\s*(applicant\\s+signature|signer\\s+signature|signature)\\s*(:|-|\\.)?\\s*(_{2,}|\\.{3,})?\\s*$")
        ]
        return patterns.first(where: { value.range(of: $0.1, options: .regularExpression) != nil })?.0
    }
    private func appendSignature() {
        guard !savedSignature.isEmpty else { return }
        if !completedDocument.isEmpty {
            completedDocument += "\n\nSignature: \(savedSignature)"
        } else {
            documentText += "\n\nSignature: \(savedSignature)"
        }
        statusMessage = "Saved typed signature inserted into the document text."
    }

    private func saveDrawingToPhotos() {
        let allStrokes = strokes + (activeStroke.isEmpty ? [] : [SignatureStroke(points: activeStroke)])
        guard !allStrokes.isEmpty else { return }
        let imageView = SignatureImageView(strokes: allStrokes)
            .frame(width: 900, height: 510)
            .background(Color.clear)
        let renderer = ImageRenderer(content: imageView)
        renderer.scale = 3
        guard let image = renderer.uiImage else {
            statusMessage = "Could not create the signature image."
            return
        }
        exportedSignatureImage = Image(uiImage: image)
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        if let data = try? JSONEncoder().encode(allStrokes),
           let value = String(data: data, encoding: .utf8) {
            savedDrawingJSON = value
        }
        statusMessage = "Signature image sent to Photos. If prompted, allow photo-library access."
    }
}

private struct SignatureDrawingCanvas: View {
    @Binding var strokes: [SignatureStroke]
    @Binding var activeStroke: [SignaturePoint]

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                draw(strokes, in: &context, size: size)
                draw([SignatureStroke(points: activeStroke)], in: &context, size: size)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let point = SignaturePoint(
                            x: value.location.x / max(geometry.size.width, 1),
                            y: value.location.y / max(geometry.size.height, 1)
                        )
                        activeStroke.append(point)
                    }
                    .onEnded { _ in
                        if !activeStroke.isEmpty {
                            strokes.append(SignatureStroke(points: activeStroke))
                            activeStroke.removeAll()
                        }
                    }
            )
        }
    }

    private func draw(_ items: [SignatureStroke], in context: inout GraphicsContext, size: CGSize) {
        for stroke in items where !stroke.points.isEmpty {
            var path = Path()
            let first = stroke.points[0]
            path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
            for point in stroke.points.dropFirst() {
                path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
            }
            context.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct SignatureImageView: View {
    let strokes: [SignatureStroke]

    var body: some View {
        Canvas { context, size in
            for stroke in strokes where !stroke.points.isEmpty {
                var path = Path()
                let first = stroke.points[0]
                path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                for point in stroke.points.dropFirst() {
                    path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                }
                context.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
        }
    }
}


private struct CameraDocumentScanner: UIViewControllerRepresentable {
    let onImagesCaptured: ([UIImage]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onImagesCaptured: onImagesCaptured)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {
        context.coordinator.onImagesCaptured = onImagesCaptured
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        var onImagesCaptured: ([UIImage]) -> Void

        init(onImagesCaptured: @escaping ([UIImage]) -> Void) {
            self.onImagesCaptured = onImagesCaptured
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var images: [UIImage] = []
            for pageIndex in 0..<min(scan.pageCount, 30) {
                images.append(scan.imageOfPage(at: pageIndex))
            }
            controller.dismiss(animated: true) {
                self.onImagesCaptured(images)
            }
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            controller.dismiss(animated: true)
        }
    }
}


private struct PDFSignaturePlacementView: UIViewRepresentable {
    let url: URL
    let onTap: (Int, CGPoint) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTap: onTap)
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = PDFDocument(url: url)

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tap.delegate = context.coordinator
        view.addGestureRecognizer(tap)

        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        pan.minimumNumberOfTouches = 1
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)

        context.coordinator.pdfView = view
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        context.coordinator.onTap = onTap
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var pdfView: PDFView?
        var onTap: (Int, CGPoint) -> Void

        init(onTap: @escaping (Int, CGPoint) -> Void) {
            self.onTap = onTap
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // Keep PDF scrolling and page navigation available while selecting a position.
            true
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            updateSignaturePosition(at: recognizer.location(in: pdfView))
        }

        @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard recognizer.state == .ended, let pdfView else { return }
            updateSignaturePosition(at: recognizer.location(in: pdfView))
        }

        private func updateSignaturePosition(at location: CGPoint) {
            guard let pdfView,
                  let document = pdfView.document,
                  let page = pdfView.page(for: location, nearest: false) else { return }

            let pagePoint = pdfView.convert(location, to: page)
            let bounds = page.bounds(for: .mediaBox)
            guard bounds.width > 0, bounds.height > 0 else { return }

            let normalized = CGPoint(
                x: min(max((pagePoint.x - bounds.minX) / bounds.width, 0), 1),
                y: min(max((bounds.maxY - pagePoint.y) / bounds.height, 0), 1)
            )
            onTap(document.index(for: page), normalized)
        }
    }
}


private struct PDFReviewPreviewView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displayBox = .mediaBox
        view.backgroundColor = .secondarySystemBackground
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }
}

private final class DOCXTextExtractor: NSObject, XMLParserDelegate {
    private(set) var text = ""
    private var insideText = false
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = qName ?? elementName
        if name == "w:t" || name.hasSuffix(":t") { insideText = true }
        if name == "w:tab" || name.hasSuffix(":tab") { text += "\t" }
        if name == "w:br" || name.hasSuffix(":br") { text += "\n" }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) { if insideText { text += string } }
    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let name = qName ?? elementName
        if name == "w:t" || name.hasSuffix(":t") { insideText = false }
        if name == "w:p" || name.hasSuffix(":p") { text += "\n" }
    }
}