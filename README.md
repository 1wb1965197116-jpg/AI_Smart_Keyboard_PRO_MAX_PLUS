# AI Smart Keyboard PRO MAX PLUS, first version

A SwiftUI iOS container and custom keyboard extension, plus a separate FastAPI AI server. This is a starter scaffold, not a deployed service. First version supports rewriting, tone changes, grammar correction, preview and insertion. Calendar, scanning, sports, signatures and other planned features are not included.

## Open and build on a Mac

1. Install Xcode (with iOS 16 or newer SDK), Xcode command line tools, and [XcodeGen](https://github.com/yonaskolb/XcodeGen). For example, with Homebrew: `brew install xcodegen`.
2. In Terminal, `cd` into this folder and run `xcodegen generate`. Open the resulting `AISmartKeyboard.xcodeproj` in Xcode. The project file and generated property lists and entitlements are produced from `project.yml`.
3. In `project.yml`, change both bundle identifiers to unique identifiers under your Apple Developer account, then change the App Group in both target entitlements to a group registered to that account. Change `SharedConfiguration.group` in `Shared/Configuration.swift` to exactly the same group. Regenerate with `xcodegen generate` after changing project.yml. Select your signing team for both targets in Xcode and enable that App Group for both. A development account and device provisioning may be required.
4. Select the AISmartKeyboard scheme and build/run on an iPhone. In the app, enter and save the deployed backend base URL (HTTPS, no query or fragment). The app appends `/v1/transform`. In iPhone Settings > General > Keyboard > Keyboards, add Smart Keyboard and enable Allow Full Access.
5. In a host app, select text and tap Rewrite, Tone or Grammar. For Tone, enter a tone first. Review the result, then tap Insert result. The selected text is replaced only if the same selection is still exposed by the host. Alternatively type or paste input into the keyboard AI input field, request an action, and insert the output at the host cursor. Some apps do not expose selections or permit third-party keyboards; secure fields use the system keyboard. The keyboard's keys enter text into the host, not the keyboard's AI input field. Input fields can be filled using normal iOS editing controls/paste.

## Backend

Requires Python 3.10 or later. From this folder:

```sh
python3 -m venv .venv
source .venv/bin/activate
pip install -r backend/requirements.txt
export AI_PROVIDER=openai
export OPENAI_MODEL=gpt-4o-mini
export OPENAI_API_KEY='your-key-here'
uvicorn backend.main:app --host 127.0.0.1 --port 8000
```

Do not commit the key or put it in the iOS app. Keep it in the server's environment or a managed secret. Set your own provider account, billing and API key. The environment selects the provider; this starter implements `openai` only and rejects other values. The selected model must be available to your account. Use `GET /health` for a liveness check and `POST /v1/transform` with JSON `{"text":"Hello there", "action":"tone", "tone":"professional"}`; valid actions are `rewrite`, `tone`, `grammar`. It returns `{"text":"..."}`. For local command-line testing, HTTP on localhost is fine, but the iOS app accepts only HTTPS endpoints, so use a separately configured HTTPS server for device testing.

`render.yaml` is an optional Render Blueprint, not a deployment. When you choose to deploy, configure the secret environment variable in Render and use its HTTPS URL in the app. Deployment and provider usage may incur costs.

## Important before public use

The prototype endpoint has no user authentication, rate limiting, abuse controls, or quotas: anyone who finds its URL can use your key and generate charges. Add proper user authentication, authorization, rate limits, quotas and monitoring before publishing. Do not ship a shared client secret in the app: it can be extracted. Consider provider retention, privacy notices and App Store privacy disclosures. Only text intentionally submitted for an AI action is sent to the backend and provider, but do not submit sensitive information. Apple Full Access is required for network access. The keyboard is a basic English layout and does not yet include numbers, punctuation, long-press, autocorrect or full accessibility/localization. Host apps can restrict third-party keyboards and selection visibility.

No live provider or real-device build has been performed in this package. Verify signing, shared settings, typing, selections, Full Access and network behavior on a physical iPhone before release.
