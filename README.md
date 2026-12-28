# B2B AI Lead Qualification & CRM Pipeline (n8n + Supabase + OpenAI + Telegram)

Production-ready B2B lead intake, AI scoring, Telegram CRM workflow, and SLA escalation monitor built in **n8n** with **Supabase (PostgreSQL)** audit logging.

> **Demo Video:** [[Watch 70-second Walkthrough on YouTube](https://youtu.be/XXS_zmmPjFA](https://youtu.be/Qq08g0s26Ao))

---

## Business Problem & Solution

Inbound B2B forms generate spam, prompt-injection attempts, duplicates, and unprioritized requests that slow down sales teams. This pipeline automates the entire first-response cycle:

1. **Secure Intake & Filtering (`WF1`)** — Validates `X-Webhook-Secret`, sanitizes inputs, detects prompt-injection patterns, and blocks duplicate emails within 24 hours before spending LLM tokens.
2. **AI Qualification + Deterministic Routing (`WF1`)** — Scores leads (`0–100`) using `gpt-4.1-mini` with strict JSON output, applies deterministic business rules (`Hot` / `Warm` / `Low` / `Spam`), suppresses spam silently, dispatches actionable lead cards to Telegram, and sends (or dry-runs) a personalized agency email reply via SMTP.
3. **One-Click Telegram CRM (`WF2`)** — Sales managers update lead status (`In progress`, `Qualified`, `Spam`) directly from inline buttons under the Telegram card; every transition updates PostgreSQL and writes an audit record with manager attribution.
4. **SLA Escalation Monitor (`WF3`)** — Periodically checks for unaddressed `Hot` and `Warm` leads past the SLA threshold (default: `60` minutes) and replies directly to the original Telegram card so managers can jump straight to it.
5. **Global Error Alerting (`WF0`)** — Captures any execution failure across `WF1–WF3` and sends a formatted HTML diagnostic alert to Telegram.

---

## Architecture

```text
Website / Form / API (POST /webhook/lead-intake)
        │
        ▼
[WF1] Validate & Sanitize ──► 401 / 400 (Invalid)
        │
        ▼
      24h Duplicate Check (PostgreSQL) ──► 200 Duplicate (Logged)
        │
        ▼
      Insert Raw Lead ──► OpenAI gpt-4.1-mini (JSON) ──► Deterministic Router
        │
        ├── Spam ──► DB Update + Audit Log ──► 200 OK (Silent)
        └── Hot / Warm / Low ──► Telegram Card (Inline Buttons)
                                       │
                                       ├── Save telegram_message_id
                                       └── DRY_RUN=false ? SMTP Reply : Log Dry Run

[WF2] Telegram Callback Trigger ──► Update leads.status ──► Log lead_events ──► Edit Card
[WF3] Schedule Trigger (15 min) ──► Overdue Hot/Warm (>60 min) ──► Reply Alert ──► Mark Escalated
[WF0] Error Trigger (WF1–WF3)   ──► Formatted Error Alert to Telegram
```

---

## Repository Structure

```text
.
├── workflows/
│   ├── WF0-Global-Error-Handler.json
│   ├── WF1-Lead-Intake-AI-Qualification.json
│   ├── WF2-Telegram-CRM-Actions.json
│   └── WF3-SLA-Escalation-Monitor.json
├── schema.sql          # PostgreSQL / Supabase tables, constraints, indexes, trigger
├── demo-form.html      # Optional standalone web form for local testing/demo
├── SETUP.md            # Step-by-step deployment & configuration guide
└── README.md
```

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| Orchestration | n8n (self-hosted / Docker) |
| Database & Audit Log | Supabase (PostgreSQL) — `leads` + `lead_events` |
| LLM Scoring | OpenAI `gpt-4.1-mini` (Structured JSON output) |
| Sales CRM UI & Alerts | Telegram Bot API (Inline Keyboard + Callback Queries) |
| Outbound Email | SMTP (with `DRY_RUN` safety switch) |

---

## Key Engineering Highlights

* **Zero SQL Injection Risk:** All PostgreSQL queries use parameterized bindings (`$1`, `$2`, ...) and atomic CTEs (`WITH upd AS (...) INSERT INTO lead_events ...`).
* **Prompt-Injection Defense:** Regex pre-screening (`Validate & Sanitize`) forces detected attacks to `Spam` in `Deterministic Router` regardless of LLM score.
* **Cost Control:** 24-hour email deduplication (`email_normalized`) runs *before* the OpenAI node.
* **Safe Testing (`DRY_RUN`):** Enabled by default (`true`) so test leads log `email_dry_run` without emailing external addresses.
* **Noise-Free Telegram Trigger:** `WF2` ignores regular chat messages (e.g., `/start`) and only processes valid `callback_query` actions.
* **HTML Escaping:** Error alerts (`WF0`) and SLA alerts (`WF3`) escape `<`, `>`, `&` to prevent Telegram HTML parse failures.

---

## Quick Start

See **[SETUP.md](./SETUP.md)** for full step-by-step setup (Supabase schema, credentials, placeholders, error workflow linking, and `curl` test commands).

---

## License

MIT
