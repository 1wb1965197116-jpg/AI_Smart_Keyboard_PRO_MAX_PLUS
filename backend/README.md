# AI Smart Keyboard backend

This Node.js service keeps the OpenAI API key on the server and exposes a small endpoint for the iPhone Sports Message Reply Assistant.

## Endpoints

- `GET /health` — health and configuration status. It never returns the API key.
- `POST /api/sports/replies` — creates three short sports-message replies.

Example request:

```json
{
  "message": "The 49ers played a great game tonight!",
  "tone": "Friendly"
}
```

Allowed tones: `Friendly`, `Excited`, `Respectful`, `Playful rivalry`, `Short and casual`.

## Local run

Requires Node.js 20 or newer.

1. Copy `.env.example` to `.env`.
2. Put your OpenAI API key in `OPENAI_API_KEY` in the local `.env` file.
3. Run `npm install`.
4. Run `npm start`.

Never commit `.env` or put the API key in the iOS app.

## Render deployment

Create a Node web service from this repository with:

- Root Directory: `backend`
- Build Command: `npm install`
- Start Command: `npm start`
- Health Check Path: `/health`
- Environment variables:
  - `OPENAI_API_KEY`: your private OpenAI API key, entered directly in Render
  - `OPENAI_MODEL`: optional; defaults to `gpt-5.5`

Render provides `PORT` automatically. Do not add a real key to GitHub.

After deployment, copy the service's HTTPS base URL into AI Studio → Sports Message Reply Assistant → AI Backend URL.

## Safety and limits

- Message length is limited to 4,000 characters.
- Only the five supported tones are accepted.
- A basic per-IP in-memory limit allows 20 requests per minute per running instance. Use a shared rate-limit store before scaling to multiple instances.
- The server does not send messages; it only returns suggested wording.
- The iPhone user chooses whether to share a suggestion.
