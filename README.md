# AI Smart Keyboard PRO MAX PLUS

Native iPhone companion app and custom keyboard extension.

## Project structure

- `AIKeyboardApp/` — SwiftUI companion app and tab navigation.
- `AIKeyboardApp/Calendar/` — Apple Calendar connection, EventKit permission handling, event reading, and event creation.
- `AIKeyboardApp/Features/` — feature hub, birthday/holiday occasions, sports game reminders, sports message reply assistant, and local notifications.
- `AIKeyboardExtension/` — custom UIKit keyboard extension for local text entry.
- `project.yml` — XcodeGen project definition for the app and embedded keyboard extension.

## Apple Calendar synchronization

Calendar sync runs in the **companion app**. The keyboard extension does not request calendar permission.

The Calendar tab offers:
- **Full Access** — display events for the next 12 months and add events.
- **Add Events Only** — add events approved by the user without reading existing events.
- **Synchronize Now** — refresh the upcoming event list when full access is granted.
- **Create an Apple Calendar Event** — enter a title and date/time, then save it to the iPhone's default writable calendar.

On iOS 17 and later, the app uses `requestFullAccessToEvents()` and `requestWriteOnlyAccessToEvents()`. On earlier supported iOS versions, it uses the compatible `requestAccess(to: .event)` API.

The app declares `NSCalendarsFullAccessUsageDescription`, `NSCalendarsWriteOnlyAccessUsageDescription`, and the older `NSCalendarsUsageDescription` in `AIKeyboardApp/Info.plist`.

There is no separate Apple Calendar login. The app asks iOS for permission to access calendars already configured on the device. Permission can be changed later in iPhone Settings.

## Birthday and holiday reminders

The Birthday & Holiday Manager stores occasions locally on the device. When notification permission is granted, it schedules annual reminders at 9:00 AM:
- One week before: prepare a greeting or card.
- One day before: prepare tomorrow's message.
- On the day: occasion reminder.

The current form supports birthdays, anniversaries, holidays, graduations, reunions, and custom occasions. It does not yet import Contacts birthdays. Reading birthdays from Contacts would require a separate Contacts permission.

## Sports game and update reminders

The AI Studio includes a Sports Game & Update Reminders screen. Users can save a matchup, league, scheduled start time, optional people to notify, and a reminder lead time. The app schedules a local iPhone notification before the game and a follow-up prompt about three hours after the scheduled start to enter a score or result. The score/result can be shared through the iOS share sheet (including Messages), with the user choosing recipients and approving the message. This foundation does not fetch live schedules or scores and does not send messages automatically; a future sports-data service integration is required for automatic game and score detection.

## Sports score tracking and shareable game cards

The sports reminder flow now includes a game message-card composer. Users can select which team to recognize, choose a tone (good game, congratulations, friendly rivalry, fan hype, or respectful), add a score/result and personal note, preview the card wording, and share it through the iOS share sheet. The recipient selection and send action remain user-controlled. This current composer uses on-device templates; it is not yet connected to an AI model and does not generate a standalone image file.

Automatic score tracking is a separate integration still required: connect a licensed sports scores/schedules data provider through a secure backend, associate saved teams with provider IDs, refresh live/final scores, and trigger notifications when a tracked game changes status or ends. Do not put provider API keys in the iOS app or GitHub repository.

## Sports message reply assistant

The AI Studio also includes a Sports Message Reply Assistant. Paste a sports-related incoming message, review the locally detected sports keywords, choose a reply tone (friendly, excited, respectful, playful rivalry, or short and casual), and share one of the suggested replies through the iOS share sheet. This first version uses on-device keyword detection and templates; it is not connected to an AI model and does not read the Messages inbox or send replies automatically. The user must provide the message text and approve sharing.

## Secure AI reply backend

A Node.js backend now provides a real OpenAI-powered reply endpoint for the Sports Message Reply Assistant.

- `backend/server.js` — Express API with `GET /health` and `POST /api/sports/replies`.
- `backend/package.json` — Node.js dependencies and start command.
- `AIKeyboardApp/Services/AIBackendClient.swift` — iPhone networking client.
- The iPhone app lets the user enter the deployed backend's HTTPS base URL in the Sports Message Reply Assistant screen.
- The app sends only the pasted message and selected reply tone when the user taps **Generate AI Replies**.
- The backend keeps the OpenAI API key in its private environment and returns up to three suggestions. The app still offers local templates when the AI backend is not configured.

### Deploy the backend to Render

1. In Render, create a **New → Web Service** connected to this GitHub repository.
2. Select branch `feature/native-ios-calendar-foundation` while testing this feature.
3. Set **Root Directory** to `backend`.
4. Set **Build Command** to `npm install`.
5. Set **Start Command** to `npm start`.
6. Set **Health Check Path** to `/health`.
7. Add `OPENAI_API_KEY` as a private Render environment variable. Paste the key directly into Render; never put it in GitHub or the iPhone app.
8. Optionally set `OPENAI_MODEL`; the backend default is `gpt-5.5`.
9. Deploy, then open the service's `/health` URL and confirm `ok: true` and `aiConfigured: true`.
10. Copy the service's HTTPS base URL into the app's **AI Studio → Sports Message Reply Assistant → AI backend connection** field.

The backend limits message input to 4,000 characters and applies a basic per-IP request limit. Its in-memory limiter is a starter safeguard; use a shared store before scaling across multiple service instances. No API key has been added to this repository, and the backend is not deployed until you configure its Render service and private key.

## Build requirements

A native iOS app and keyboard extension must be built, signed, and installed using **Xcode on macOS**. Render and GitHub Pages cannot install a custom keyboard on an iPhone.

1. Install Xcode on a Mac.
2. Install XcodeGen.
3. Clone this repository.
4. From the repository root run:

   ```bash
   xcodegen generate
   open AISmartKeyboard.xcodeproj
   ```

5. Select the `AISmartKeyboard` scheme and an iPhone device or simulator.
6. Set your Apple Developer Team and signing identity for both app and keyboard extension targets.
7. Build and run the companion app on the iPhone.
8. On iPhone, open **Settings → General → Keyboard → Keyboards → Add New Keyboard**, then select **AI Smart Keyboard**.

## Implemented in this foundation

- SwiftUI companion app with Home, Calendar, Keyboard Setup, and AI Studio tabs.
- Native EventKit full-access and add-only permission flows.
- Upcoming calendar event list for the next 12 months.
- User-approved calendar event creation.
- Custom keyboard extension with letter keys, shift, delete, space, return, and next-keyboard controls.
- Keyboard setup instructions.
- Locally saved birthday/holiday occasions.
- Annual notification reminders with separate notification permission.

## Feature roadmap — not yet connected

The feature hub lists planned modules that still need their working workflows and AI service integration:
- AI writing, spelling/grammar, rewriting, summaries, translation, and smart replies.
- Flirt-to-message and flirt-response assistant with adjustable tone and boundaries.
- Personalized birthday/holiday greeting generation and card creation.
- Calligraphy, handwriting, signature, font, symbol, and theme studios.
- AI provider configuration for the remaining writing, translation, flirt, and creative tools. The secure server-side AI foundation is now implemented for sports replies; it still requires deployment and an API key.

No private AI API keys are stored in this repository. The current keyboard is a local text-entry keyboard and does not require Full Access. AI/network capabilities are not yet connected.

## Privacy notes

- Calendar access is requested only after the user taps a Calendar connection option.
- Add-only permission does not expose existing calendar events.
- Contacts birthday import needs separate Contacts permission.
- Local reminders need notification permission.
- AI provider keys must be stored server-side, never embedded in the iOS app or keyboard extension.

Repository: https://github.com/1wb1965197116-jpg/AI_Smart_Keyboard_PRO_MAX_PLUS
