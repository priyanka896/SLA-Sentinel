# SLA Sentinel — Architecture Document

## The Thesis

The coding agent (Gemini CLI) builds the automation, AND the runtime intelligence is AI-powered.
The same model family scaffolds the code that calls itself at runtime.
Remove any layer and the system breaks.

---

## Causal Chain (4 Layers)

```
┌─────────────────────────────────────────────────────────────────────┐
│  LAYER 1: BUILD-TIME INTELLIGENCE (Gemini CLI)                      │
│  ─────────────────────────────────────────────────────────────────  │
│  • Scaffolds REFramework from natural language prompt                │
│  • Generates Process.xaml with HTTP Request to Gemini Flash          │
│  • Populates Config.xlsx, Shipments.csv, error handling             │
│  • Compiles via uip build                                           │
│                                                                      │
│  WHY THIS ALONE IS NOT ENOUGH:                                      │
│  Impressive dev-time tooling, but the robot itself is still dumb.   │
│  Every logistics RPA demo does this.                                │
└──────────────────────────────┬──────────────────────────────────────┘
                               │ generates code that calls...
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│  LAYER 2: RUNTIME INTELLIGENCE (Gemini Flash API)                   │
│  ─────────────────────────────────────────────────────────────────  │
│  • Gemini 3.5 Flash called per-transaction inside Process.xaml       │
│  • Receives: shipment context, carrier stats, client tier           │
│  • Returns: structured JSON risk assessment                         │
│  • Has EPISTEMIC AWARENESS — knows when data is degraded            │
│                                                                      │
│  WHY THIS ALONE IS NOT ENOUGH:                                      │
│  An LLM making decisions without a UiPath project around it is a    │
│  chatbot, not an automation. Can't run unattended, can't retry,     │
│  can't be monitored in Orchestrator.                                │
└──────────────────────────────┬──────────────────────────────────────┘
                               │ output drives...
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│  LAYER 3: DYNAMIC ESCALATION (output of LLM reasoning)              │
│  ─────────────────────────────────────────────────────────────────  │
│  • Not a separate agent — it's the structured output of Layer 2     │
│  • Decides: who to notify, which channel, what urgency              │
│  • Gold pharma at 91% → account mgr + carrier lead via email+Teams  │
│  • Bronze standard at 55% → single email to ops coordinator         │
│  • The reasoning is in the prompt, not in a spreadsheet             │
│                                                                      │
│  WHY THIS ALONE IS NOT ENOUGH:                                      │
│  Escalation without prediction is reactive. You're notifying after  │
│  the breach, not before. The LLM scoring is what makes escalation   │
│  proactive.                                                         │
└──────────────────────────────┬──────────────────────────────────────┘
                               │ when it breaks...
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│  LAYER 4: SELF-HEALING (Gemini CLI + uip diagnose)                  │
│  ─────────────────────────────────────────────────────────────────  │
│  • Monitors for faulted jobs                                        │
│  • Reads Orchestrator fault log via uip diagnose                    │
│  • Identifies root cause (bad config, not bad data)                 │
│  • Patches infrastructure (Config.xlsx endpoint URL)                │
│  • Rebuilds and re-runs                                             │
│  • LLM re-scores with degraded confidence if data was affected      │
│                                                                      │
│  WHY THIS ALONE IS NOT ENOUGH:                                      │
│  Self-healing without runtime intelligence just restarts a dumb     │
│  process. Self-healing WITH runtime intelligence means the system   │
│  adapts its confidence when it knows recovery was imperfect.        │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Why Each Layer Needs the Others

| Remove this... | And the system becomes... |
|---|---|
| Layer 1 (Gemini CLI build) | A manually-built RPA with an API call. No agent story. |
| Layer 2 (Runtime LLM) | A well-scaffolded but dumb rule engine. No intelligence. |
| Layer 3 (Dynamic Escalation) | A risk scorer with no action. Interesting but useless. |
| Layer 4 (Self-Healing) | A fragile system that breaks on first config change. |

---

## Data Flow (per transaction)

```
Orchestrator Queue Item (shipment data)
        │
        ▼
┌─────────────────────┐
│  Extract fields     │  ShipmentID, Carrier, Category, Hours_To_SLA, etc.
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│  Enrich from Config │  + Historical_MissRate, + Client_Tier, + Account_Manager
└─────────┬───────────┘
          │
          ▼
┌─────────────────────────────────────────┐
│  HTTP POST → Gemini Flash API           │
│  System prompt: risk analyst persona    │
│  User prompt: all shipment context      │
│  generationConfig: temp 0.2, JSON mode  │
└─────────┬───────────────────────────────┘
          │
          ▼
┌─────────────────────────────────────────┐
│  Parse JSON Response                    │
│  {risk_pct, confidence, escalate,       │
│   escalate_to, channel, urgency,        │
│   recommended_action, reason}           │
└─────────┬───────────────────────────────┘
          │
          ├──→ Write to output DataTable (→ Excel report)
          │
          ├──→ If escalate && "email" in channel → SMTP to mapped recipients
          │
          └──→ If escalate && "teams" in channel → HTTP POST to Teams webhook
```

---

## The "Degraded Confidence" Differentiator

When scan data is stale (>24h since last scan), the LLM:
1. Adds +10-20% to its base risk estimate
2. Sets `confidence: "degraded"`
3. Explains WHY in `confidence_note`
4. This is visible in the Excel report and escalation messages

This shows **epistemic awareness** — the system knows what it doesn't know.
No rule engine can do this. No Config.xlsx lookup table can produce:
> "Widening estimate by +18% due to 54-hour scan gap. Last known position 1400km from destination."

---

## Technology Stack

| Component | Technology | Cost |
|---|---|---|
| Coding Agent | Gemini CLI | Free (1000 req/day) |
| Runtime LLM | Gemini 3.5 Flash API | Free tier (15 RPM, 1M tokens/day) |
| RPA Platform | UiPath Studio (STS) | Contest license |
| Orchestration | UiPath Cloud Orchestrator | Contest license |
| CLI Tools | uip CLI + UiPath Skills | Free |
| Email | Gmail SMTP | Free |
| Teams | Incoming Webhook | Free |
| Output | Excel (UiPath.Excel.Activities) | Included |

---

## Contest Judging Alignment

| Criterion | Weight | How We Score |
|---|---|---|
| Innovation & Idea | 40% | Runtime LLM reasoning + degraded confidence + same model builds AND reasons |
| Enterprise Relevance | 30% | Real logistics problem, real money (SLA penalties), immediately deployable |
| Integration Quality | 30% | Full lifecycle: build → run → diagnose → heal → publish → deploy → monitor |
