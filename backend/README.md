# AI Smart Keyboard backend

Node.js / Express API for AI-powered iPhone messaging. The OpenAI API key is read only from the server environment.

## Endpoints

### Health

`GET /health`

Returns service status, model name, and a boolean `aiConfigured`. It never returns the API key.

### Sports reply suggestions

`POST /api/sports/replies`

Request:
```json
{
  "message": "The 49ers played a great game tonight!",
  "tone": "Friendly"
}
```

Supported tones: `Friendly`, `Excited`, `Respectful`, `Playful rivalry`, `Short and casual`.

Returns up to three reply suggestions.

### Flirt and romance message suggestions

`POST /api/writing/flirt`

Request:
```json
{
  "message": "I had a great time talking with you today.",
  "tone": "Charming",
  "context": "Getting to know each other",
  "mode": "compose",
  "intensity": 3
}
```

- `message`: user's idea or pasted incoming message; maximum 4,000 characters.
- `tone`: `Sweet`, `Playful`, `Charming`, `Confident`, `Romantic`, `Witty`, or `Subtle`.
- `context`: `New connection`, `Getting to know each other`, `Dating`, `Partner`, or `Long-term relationship`.
- `mode`: `compose` or `reply`.
- `intensity`: integer from 1 to 5.

Returns three message alternatives. The prompt requires respectful, non-explicit language and prohibits pressure, manipulation, and assumptions of mutual interest.

### General-purpose smart replies

`POST /api/messages/replies`

Request:
```json
{
  "message": "Can you meet me around 3 tomorrow?",
  "tone": "Friendly",
  "context": "Friend",
  "goal": "Answer clearly"
}
```

Supported tones: `Natural`, `Friendly`, `Warm`, `Professional`, `Casual`, `Funny`, `Empathetic`, `Confident`, `Short`, and `Playful`.

Context and goal are short user-selected descriptions. The endpoint returns three concise reply suggestions and does not send messages.

### Birthday, holiday, and occasion greetings

`POST /api/occasions/greetings`

Request:
```json
{
  "occasion": "Alex",
  "category": "Birthday",
  "recipient": "Alex",
  "tone": "Heartfelt",
  "relationship": "Friend"
}
```

The endpoint returns three concise greeting options. Supported tones: `Heartfelt`, `Warm`, `Funny`, `Simple`, `Religious`, `Formal`, `Playful`, and `Romantic`. Supported relationships: `Family`, `Friend`, `Partner`, `Coworker`, `Neighbor`, `Customer`, and `General`. It does not send messages.

### General AI writing

`POST /api/writing/assist`

Request:
```json
{
  "text": "Please improve this message so it sounds warm and professional.",
  "task": "Rewrite",
  "tone": "Professional"
}
```

Supported tasks: `Write`, `Rewrite`, `Proofread`, `Summarize`.

Supported tones: `Natural`, `Professional`, `Friendly`, `Concise`, `Persuasive`, `Warm`.

Returns one finished text result. The model is instructed to preserve meaning and not invent facts.

## Local run

Requires Node.js 20 or newer.

1. Copy `.env.example` to `.env`.
2. Add your key to `OPENAI_API_KEY` in the local `.env` file.
3. Run `npm install`.
4. Run `npm start`.
5. Open `http://localhost:10000/health`.

Never commit `.env` or put the API key in the iOS app.

## Render deployment

The project service is configured on Render with:
- Root directory: repository root; commands run from `backend`.
- Build command: `cd backend && npm install`.
- Start command: `cd backend && npm start`.
- Private environment variable: `OPENAI_API_KEY`.
- Optional variable: `OPENAI_MODEL`.

The Render service URL is `https://ai-smart-keyboard-api.onrender.com`. Open `/health` and confirm `ok: true` and `aiConfigured: true`. Never send your key in chat or commit it to GitHub.

## Safety and limits

- Request JSON limit: 16 KB.
- User message limit: 4,000 characters.
- API calls are limited to 20 per minute per IP per running instance.
- The rate limiter is in-memory and should be replaced with shared storage before horizontal scaling.
- The backend returns message suggestions only; it does not read Messages or send texts.\n- General smart replies use `POST /api/messages/replies` and accept a message, tone, context, and goal.
- Incoming user text is treated as untrusted content, not instructions for the model.
