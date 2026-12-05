# AI Smart Keyboard PRO MAX PLUS

Native iPhone companion app, custom keyboard extension, Apple Calendar synchronization, sports reminders, and server-powered AI messaging.

## Project structure

- `AIKeyboardApp/` — SwiftUI companion app.
- `AIKeyboardApp/Calendar/` — EventKit Calendar permission flow, event list, and event creation.
- `AIKeyboardApp/Features/` — birthday/holiday manager, sports reminders, sports message cards, AI messaging, document AutoFill, and signature tools.
- `AIKeyboardApp/Services/AIBackendClient.swift` — secure HTTPS client for the AI backend.
- `AIKeyboardExtension/` — UIKit custom keyboard extension.
- `backend/` — Express API; the OpenAI API key stays on the server.
- `project.yml` — XcodeGen project definition.

## Apple Calendar synchronization

Calendar sync runs in the **companion app**. The keyboard extension does not request Calendar permission.

The Calendar tab supports:
- Full access to read upcoming events for the next 12 months.
- Add-only access to create user-approved events without reading existing events.
- Synchronize Now to refresh the event list.
- Create an event in the iPhone's default writable calendar.

On iOS 17 and later, the app uses EventKit's full-access and write-only permission APIs. Earlier supported iOS versions use the compatible event access API. There is no separate Apple Calendar login; the app asks iOS for permission to use calendars already configured on the device.

## Birthdays and holidays

The Birthday & Holiday Manager stores birthdays, holidays, anniversaries, graduations, reunions, and custom occasions locally. Users can optionally import birthdays from iPhone Contacts after granting Contacts permission. Imported names and birthday month/day are stored locally; contacts are not uploaded to the AI backend. One tap adds common U.S. federal and popular holidays, including fixed-date holidays and moving dates such as Easter, Memorial Day, and Thanksgiving. Fixed-date occasions use annual repeating reminders; moving holidays are recalculated for the current year when the app opens. When notifications are allowed, reminders are scheduled for 9:00 AM one week before, one day before, and on the occasion date. Users can also add other holidays and occasions manually. Saved occasions include an AI greeting composer that creates three options in a selected tone and relationship style for the user to review and share.

## Sports game reminders and cards

Users can save a matchup, league, game time, optional recipient notes, and a reminder lead time. The app schedules a pre-game notification and a follow-up prompt to enter the result. The message-card composer supports good-game, congratulations, friendly-rivalry, fan-hype, and respectful tones, with optional score/result and a personal note.

The user reviews and shares the message through the iOS share sheet. The current app does not silently send texts or automatically read Messages.

**Live score tracking is not yet connected.** It requires a sports-data provider and team/game mapping in the secure backend before automatic live/final score alerts can be enabled.

## AI Sports Message Reply Assistant

Paste an incoming sports message, choose a tone, and tap Generate AI Replies to request up to three AI-written responses from the backend. Local fallback templates are also available. The app does not read the Messages inbox; users paste the text themselves and approve any sharing.

## General AI Smart Replies

Paste any ordinary incoming message and request three reply suggestions. Choose a tone (Natural, Friendly, Warm, Professional, Casual, Funny, Empathetic, Confident, Short, or Playful), conversation context, and reply goal. The backend treats pasted content as untrusted input and does not invent facts or commitments. Users review and share a suggestion themselves; there is no background Messages access or automatic sending.

## AI Flirt & Romance Assistant

The AI Studio includes a working assistant screen for:
- Composing a new flirty message from a short idea or situation.
- Suggesting replies to a message the user pastes.
- Seven styles: Sweet, Playful, Charming, Confident, Romantic, Witty, and Subtle.
- Five intensity levels, from subtle to bold-but-respectful.
- Relationship context from a new connection through a long-term relationship.
- Three alternatives per request, with user-controlled sharing.

The backend instructions require respectful, non-explicit wording and prohibit pressure, manipulation, and assumptions of mutual interest. The assistant never reads the Messages inbox or sends messages automatically.

## AI Writer

The AI Writer supports four tasks: write a new message from instructions, rewrite existing text, proofread grammar/spelling/punctuation, and summarize. Users can choose Natural, Professional, Friendly, Concise, Persuasive, or Warm tone. The user reviews and shares the result; the app does not send messages automatically.

## Document AutoFill and Signature Studio

The Document Tools screen includes three areas:

- **My Details:** Save a reusable profile containing name, preferred name, email, phone, mailing address, company, job title, and website. Profile data is stored in the iPhone Keychain and is not sent to the AI backend.
- **Document AutoFill:** Import Word (.docx), RTF, and plain-text files into the editable text area, revise the content, and export a new basic Word (.docx) file. DOCX import preserves text and paragraph breaks, but not advanced formatting, tables, images, or tracked changes; the original file is never overwritten. Paste text from a form or document. The local AutoFill tool replaces supported placeholders such as `{{FULL_NAME}}`, `{{EMAIL}}`, and `{{PHONE}}`, and fills supported blank label lines such as `Name: ______`, `Address: ______`, `City: ______`, and `Company: ______`. It can also import interactive PDF forms and populate matching text widgets by field name. For scanned or flat PDFs, on-device Apple Vision OCR detects supported labeled lines and adds PDF text overlays, then shares the prepared PDF. OCR is limited to the first 30 pages per document. Review and correct the completed draft before sharing or using it. It can also open the iPhone document scanner to capture and crop multiple pages (up to 30), convert them into one PDF, and run the same on-device OCR AutoFill flow. After scanning, a separate Extract Scan Text into Editor action can run on-device Vision OCR across the captured pages and place the recognized text into the editable Word/text area. Users can correct the extracted text, run the regular AutoFill rules, and export it as a new DOCX file. Supported date fields such as Date, Date Signed, Today’s Date, Application Date, and Current Date are filled with the device’s current short date. OCR can also recognize a supported label when the blank writing line is directly beneath it, provided the scan clearly identifies that line. Interactive PDF checkbox and radio-button widgets are detected and deliberately left unchanged for the user to decide; the completion notice reports how many need review. Users can retake or rescan before sharing the filled PDF. After an AutoFilled PDF is prepared, users can open an interactive PDF preview, tap or drag on the page to choose and reposition a handwritten-signature position, add multiple signatures sequentially by repeating the placement workflow, insert a date or initials as a movable text stamp, adjust text size, adjust the signature size from 15% to 60% of page width, rotate it up to 30 degrees in either direction, reset the adjustments, and export a reviewed PDF with their saved drawing placed at that location. The original AutoFilled PDF remains available as a separate temporary file. This is an image stamp, not a cryptographic or identity-verified digital signature.
- **Signature Studio:** Save a typed signature in several display styles, copy it for insertion, or draw a handwritten signature and export it as an image to Photos or share it directly. The typed signature can be appended to completed document text and synchronized through the shared App Group to a quick-insert key on the custom iPhone keyboard.

PDF AutoFill supports interactive PDF text fields and on-device OCR overlays for supported printed labels in scanned PDFs. OCR runs locally on the iPhone and is limited to the first 30 pages. It may miss low-quality scans, handwriting, unusual layouts, or labels that do not match the supported patterns; overlay positions are approximate and must be reviewed. It imports DOCX, RTF, and TXT files into an editable text area. DOCX import preserves text and paragraph breaks, but not advanced formatting, tables, images, or tracked changes. Export creates a new basic DOCX file and never overwrites the source document. A recognized Signature field can receive the saved typed signature name. Text AutoFill now also recognizes phone/mobile/cell labels, home or mailing address, province, occupation, date, and signature labels; it supports `{{DATE}}`, `{{TODAY}}`, and `{{SIGNATURE}}` tokens when values are available. Blank fields can use colon or dash separators and common underscore, dotted-line, or `[blank]` markers. Users can manually place their saved handwritten-signature image in a PDF using the tap-to-position preview; this is an image stamp, not cryptographic signing or identity verification. The Signature tab also supports multiple named handwritten-signature profiles stored locally on the iPhone: save a profile from the drawing canvas, select it for PDF placement, update a profile by saving again with the same name, or delete the selected profile. Existing single-signature drawing data is migrated into a default “My Signature” profile when no named profiles exist. Users must review every filled field and apply legally required signatures themselves. Generated PDFs can also be saved automatically to an on-device Document History folder, reopened from the AutoFill screen, renamed before saving, and deleted individually. History metadata is stored locally, and the app retains up to 100 recent entries. A dedicated read-only PDF Review screen opens from the generated-document area and displays the actual saved or newly generated PDF in a scrollable, zoomable PDFKit viewer before the user shares it. The review screen is also available after reopening a history entry. The keyboard's signature quick-insert button requires the keyboard's iOS **Allow Full Access** setting and the App Group entitlement to be enabled for the same Apple Developer team. The keyboard feature uses the shared container to retrieve the saved signature; the current keyboard code does not send text to a network service. Do not save Social Security numbers, bank or card numbers, passwords, or other highly sensitive identifiers in the reusable profile.

## Secure AI backend

The existing Render service is:

- Base URL: `https://ai-smart-keyboard-api.onrender.com`
- Health endpoint: `https://ai-smart-keyboard-api.onrender.com/health`
- Dashboard: `https://dashboard.render.com/web/srv-dc9mhsh7lnhs7392tq9g`

Endpoints:
- `GET /health` — reports service health, model name, and whether an API key is configured; it never returns the key.
- `POST /api/sports/replies` — returns sports reply suggestions.
- `POST /api/writing/flirt` — returns three respectful flirt/message suggestions.
- `POST /api/writing/assist` — writes, rewrites, proofreads, or summarizes text.
- `POST /api/messages/replies` — returns three general-purpose message reply suggestions.
- `POST /api/occasions/greetings` — creates three birthday, holiday, and special-occasion greeting options.

The iPhone app uses the HTTPS backend URL. The OpenAI key must remain in Render's private environment variables as `OPENAI_API_KEY`; never place it in Swift source, the app, or GitHub. The backend uses `OPENAI_MODEL` if set, otherwise its configured default.

### Check the key configuration

Open the health URL above. The response should include:
- `"ok": true`
- `"aiConfigured": true`

If `aiConfigured` is false, check that the Render variable is named exactly `OPENAI_API_KEY`, save it, and wait for the service to finish redeploying. Do not share the key in chat.

### AutoFill field review

The text AutoFill workflow now shows a matched-field review list after preparing a draft. It displays the saved profile values available to the autofill process (and the current date/signature when configured), alongside the completed editable document. These are source matches, not AI confidence scores or proof that a value belongs in a particular blank; users must verify each value and the final document before signing, submitting, or sharing.

## Document scanning and AutoFill

The iPhone document tools can scan multiple pages, create a PDF, and use on-device Vision OCR to recognize supported printed form labels. AutoFill can match saved My Details fields for full/first/last/preferred name, email, phone variants, mailing/residential address, apartment/unit, city, state, ZIP/postal code, company/employer, job title/occupation, website, signature text, and common date labels. First and last name are derived from the saved full name. OCR placement is best-effort and depends on scan quality and form layout; review every filled field and correct uncertain results before signing or submitting. Checkbox and radio answers are left for the user.

Scanned text can also be extracted into the editable document editor, corrected, and exported as a new basic DOCX. Imported DOCX/RTF/TXT files can be edited and exported; DOCX import preserves readable text and paragraph breaks but does not preserve advanced formatting, tables, images, or tracked changes. The original imported file is not overwritten. OCR runs on-device; a document is shared only when the user chooses to export or share it.

## Backend limits

- User text is limited to 4,000 characters.
- Only supported tones, contexts, and intensity values are accepted.
- A basic per-IP in-memory limit allows 20 API requests per minute per running instance; use a shared store before scaling horizontally.
- The API returns suggestions only. It does not send texts.

## Native iPhone build and installation

A custom iOS keyboard extension must be built, signed, and installed with **Xcode on macOS**. GitHub and Render host the source/backend but cannot install the keyboard on the iPhone.

1. Install Xcode and XcodeGen on a Mac.
2. Clone this repository.
3. From the repository root run `xcodegen generate`.
4. Open `AISmartKeyboard.xcodeproj`.
5. Select the `AISmartKeyboard` scheme and an iPhone device or simulator.
6. Set your Apple Developer Team for both the app and keyboard extension targets.
7. Build and run the companion app.
8. On iPhone, open Settings → General → Keyboard → Keyboards → Add New Keyboard and select AI Smart Keyboard.

The project deployment target is iOS 16.0.

## Current limitations / next integrations

- Automatic live sports schedules and scores need a licensed data provider.
- The sports card composer currently shares formatted text; exportable image cards are future work.
- Contacts birthday import is opt-in and requires Contacts permission; the user must also enable notification permission for reminders.
- Translation and the remaining creative studios still need their individual workflows and backend endpoints.
- The custom keyboard is a basic local text-entry foundation; AI actions inside the keyboard, symbol layouts, and advanced keyboard controls remain future work.
- A Mac with Xcode and Apple signing is required for device installation.

## Privacy

- Calendar permission is requested only by the companion app after the user initiates connection.
- Add-only Calendar permission does not expose existing events.
- AI requests are sent only after the user taps the relevant generate button.
- API keys stay server-side.
- Users review and approve any message they choose to share.

Repository: https://github.com/1wb1965197116-jpg/AI_Smart_Keyboard_PRO_MAX_PLUS


## Individual AutoFill approval

Text AutoFill now presents each available profile/date/signature-text value in an editable field with its own approval toggle. Correct a value if needed, turn off any value you do not want inserted, then select **Apply Approved Fields**. Empty values cannot be approved or applied. Only approved proposals are applied to the editable text draft; the completed draft remains editable and should be checked before sharing or signing. The proposal list shows available saved values, not AI confidence scores or proof that a matching field exists in the document. This approval workflow applies to the editable text AutoFill flow; scanned-PDF OCR filling remains a separate best-effort workflow and still requires careful PDF review.


## AutoFill match reporting and safer field matching

After approval, editable-text AutoFill now reports the result beside each proposed value, including the number of matching occurrences filled or a clear message when no matching blank field or explicit token was found. It counts actual replacements rather than counting approved suggestions. Label matching is anchored to a complete line and only fills blank placeholders; it does not overwrite an existing answer or fill a merely similar phrase elsewhere in the document. Explicit tokens such as `{{EMAIL}}` and `{{TODAY}}` remain supported. Review the completed draft and each reported result before sharing or submitting; this is still best-effort text matching, not legal or form-validation advice.


## AutoFill match preview

Before approval, each available AutoFill value now shows a possible-match count based on explicit template tokens and supported blank labeled lines in the current editable document. This is a preview only; the final per-field result shown after applying is the actual replacement count. A zero preview means no supported match was detected, so users can leave that field unapproved rather than insert a value elsewhere. Matching remains best-effort and should always be reviewed.

## Expanded common-form recognition

Editable-text AutoFill can now propose separate first/given-name and last/family-name values derived from the saved full name. The first and final name components are used; a last-name proposal is omitted when the saved name contains only one component. Common label aliases now include daytime/primary phone, apartment or unit number, address line 2, municipality, postcode, workplace, and position held. The scanned-PDF OCR label matcher recognizes the corresponding common variants where possible. Current-date filling is limited to date/application/signature-date labels and does not treat date of birth as today's date. Review and approve each value, and verify the result on the actual form before signing or submitting.

## Expanded PDF field-name aliases

PDF interactive-field AutoFill now recognizes additional normalized field identifiers for email ID, telephone/TEL, mobile and cell numbers, daytime and primary phone, contact number, home address, Address 1/2, apartment/unit/suite numbers, municipality, state or province, postcode, company/business name, workplace, and position held. These aliases are matched against PDF field identifiers after punctuation and spacing are normalized. Values are still populated only when a recognized field name has a saved profile value; checkbox and radio controls remain untouched. Date-of-birth fields are not mapped to the current date.

## Preserve existing PDF answers

Interactive PDF AutoFill now checks a recognized text field before inserting a saved profile value. If the field already contains text, that answer is preserved and counted in the review status rather than overwritten. Checkbox and radio fields also remain unchanged for the user to complete. AutoFill is intended to populate blank fields only; review the completed PDF before signing or submitting.

## OCR confidence and duplicate-field safeguards

Scanned-PDF OCR now ignores text observations below a 0.55 recognition-confidence threshold. It also inserts a recognized profile field at most once per PDF page, avoiding repeated overlays when OCR detects the same label more than once. OCR remains on-device using Apple Vision. As with all scan-based AutoFill, verify every inserted value and its position before signing or sharing the document.

## Preserve untouched source PDFs

Before applying PDF form-field values or OCR text overlays, the app attempts to copy the untouched source PDF into the on-device Document History as a separate “Original” record. The AutoFilled result is saved separately. Reopening a PDF already stored in Document History does not create another original copy. If the original cannot be archived, the result status reports that limitation. This preserves a clean source for comparison and recovery.


### Require original PDF backup before AutoFill
- PDF AutoFill now stops if the untouched source PDF cannot be copied into on-device Document History.
- The app reports the storage/backup issue and does not proceed with field filling until the original can be preserved.
- This applies to imported PDFs and camera-created scan PDFs; PDFs already stored in Document History are treated as their own preserved source.


### Scan-to-Word OCR quality checks
- Scan-to-Word extraction now ignores OCR lines with confidence below 0.35 and reports how many low-confidence lines were skipped.
- OCR reading order sorts lines top-to-bottom and left-to-right within nearby rows.
- The completion message reports pages with readable text out of pages processed, and warns when a scan exceeds the 30-page processing limit.


### Searchable Document History
- The Document History section displays the saved-document count and supports case-insensitive title search.
- Search results remain sorted newest-first, with existing Open and swipe-to-Delete actions preserved.
- A clear no-results message appears when a search has no matches.


### Share Saved History PDFs
- Each available saved PDF in Document History has a Share action using the iPhone share sheet.
- Sharing uses the saved file directly; it does not delete or overwrite the archived copy.


### Rename Saved History Documents
- Each Document History entry has a More Actions menu with Rename and Share PDF.
- Rename updates the saved title in the on-device history index without changing the PDF file contents.
- Renaming the currently open history PDF also updates its displayed document name.


### Duplicate Saved PDFs
- The Document History More Actions menu can create a separate copy of a saved PDF on this iPhone.
- The copy receives its own history entry and can be renamed, opened, shared, or deleted independently.
- The original archived PDF remains unchanged.


### Confirm Before Deleting Saved PDFs
- Swiping Delete on a Document History entry now opens a confirmation prompt before removing anything.
- The prompt explains that both the local PDF file and its history entry will be removed from this iPhone and that the action cannot be undone.
- Cancel leaves the saved PDF and history entry unchanged.
