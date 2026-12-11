# Fleet Defect Automation with n8n

**A technician writes a defect report in plain words. An AI reads it, the code checks it, and a work order opens in the maintenance system by itself. If anything is unclear, the chief engineer decides first.**

Built with **n8n** (workflow automation), a **local LLM** (Ollama, `qwen2.5:7b`) and the **Sky Sync** fleet maintenance system as the system of record ([live demo](https://salemyousry4-design.github.io/skysync-ai-demo/)).

---

## The problem

In aviation maintenance, a defect is often reported by voice, on paper, or in a chat message: *"after landing SK-103 the TGB chip light came on, pilot felt pedal vibration"*. Someone then has to retype it into the maintenance system, choose the aircraft, the urgency and the work order type. That is slow, and a report can get lost between shifts.

## What the automation does

### Workflow 1: defect report → work order

```
Technician form ──┐
                  ├─► Sky Sync: fleet list ─► AI: extract JSON ─► Validate in code ─► Needs a human?
Telegram message ─┘                                                                    │        │
                                                                                      no       yes
                                                                                       │        ▼
                                                                                       │   Telegram: ask chief engineer
                                                                                       │   Wait for the chief engineer's form
                                                                                       │   Approved? ── no ─► Telegram: rejected
                                                                                       ▼        │ yes
                                                    Sky Sync: open work order ◄────────┴────────┘
                                                    Sky Sync: get work order no. ─► Telegram: confirm
```

1. **Two ways in:** a web form (n8n Form Trigger) or a Telegram message to a bot.
2. **Fleet list first:** the workflow asks Sky Sync's REST API for the real tail numbers, so the AI only chooses from aircraft that exist.
3. **AI extraction:** the LLM turns free text into JSON with a fixed schema (Ollama structured outputs): `aircraft_id`, `defect`, `system`, `urgency` (LOW / MEDIUM / HIGH), `work_order_type`, `title`, `confidence`.
4. **The code checks the AI:** the tail number must be in the fleet, the values must be in the allowed lists, and confidence must be at least 0.7. The model is never trusted blindly.
5. **Human in the loop:** if any check fails, the chief engineer gets a Telegram message with a link to a short form (approve / reject, correct the tail, correct the urgency). The workflow waits until they answer.
6. **Action:** the work order is created in Sky Sync through its API, and the technician gets the work order number back.

### Workflow 2: daily fleet summary

Every morning at 07:00 (or on demand from a form), n8n reads the Sky Sync dashboard, the code computes the facts (readiness, risky aircraft, overdue maintenance), and the LLM writes a short briefing that goes to the commander on Telegram. Example output from a real run:

> 60% readiness.
> - SK-103: High health risk (60/100), 2 work orders not signed off.
> - SK-104: High health risk (63/100), maintenance due today.
> - SK-105: Maintenance overdue, grounded.
>
> Main action: Sign off work orders and address SK-105's maintenance.

## Screenshots

**Workflow 1 in n8n: defect report → AI → checks → (chief engineer) → work order**

![Workflow 1](screenshots/01-workflow-defect-to-work-order.png)

| The technician's form | The chief engineer's review (AI could not tell which aircraft) |
|---|---|
| ![Technician form](screenshots/02-technician-form.png) | ![Chief engineer review](screenshots/03-chief-engineer-review.png) |

**The result in Sky Sync: work orders opened by the automation (top two), next to ones opened by hand**

![Sky Sync work orders](screenshots/04-skysync-work-orders.png)

**Workflow 2: daily fleet summary**

![Workflow 2](screenshots/05-workflow-daily-summary.png)

![Daily briefing](screenshots/06-daily-briefing.png)

## Tested runs

| Input | Path | Result |
|---|---|---|
| "After landing SK-103 the TGB chip light came on and the pilot felt pedal vibration" | automatic | Work order **[HIGH] TGB Chip Light + Vibration** (INSPECTION) opened on SK-103 |
| "One of the aircraft makes a strange noise, not sure which one" | human review (tail unknown, low confidence) | The chief engineer set SK-104 / MEDIUM, then the work order opened |
| "Send it now" form | daily summary | The briefing above |

## Design choices

- **The LLM extracts, the code decides.** Numbers and facts in the summary are computed in code; the LLM only words them.
- **Local model.** Maintenance data stays on the machine (Ollama). Any OpenAI-compatible model can replace it by changing two settings.
- **Settings, not hard-coding.** URLs, tokens and chat ids come from environment variables (`.env`), so the same workflows run on another server.
- **Telegram without a public URL.** The bot is polled (`getUpdates` every 15 s, offset kept in n8n static data), so it works on a laptop behind a firewall.

## Run it

Needs: Node.js 20+, [n8n](https://docs.n8n.io/), Python 3 (for the Sky Sync demo server), [Ollama](https://ollama.com) with `ollama pull qwen2.5:7b`.

```powershell
git clone https://github.com/salemyousry4-design/skysync-ai-demo ..\skysync-ai-demo
copy .env.example .env        # optional: add your Telegram bot token and chat id
.\start.ps1                   # starts Sky Sync on :8000, imports the workflows, starts n8n on :5678
```

Then open:

- `http://localhost:5678/form/fleet-defect-form`: report a defect
- `http://localhost:5678/form/fleet-daily-summary-now`: send the fleet summary now
- `http://localhost:8000`: Sky Sync, to see the new work order

Without a Telegram token everything still runs; the messages are just not sent.

## Files

```
workflows/defect-report-to-work-order.json   workflow 1 (n8n export)
workflows/daily-fleet-summary.json           workflow 2 (n8n export)
start.ps1                                    starts the demo with the settings from .env
.env.example                                 the settings you can change
screenshots/                                 the pictures above
```

All aircraft, reports and people in this project are fictional sample data.

---

Built by **Salem Yousry**, Apache pilot turned AI engineer · [GitHub](https://github.com/salemyousry4-design)
