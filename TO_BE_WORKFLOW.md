# SLA Sentinel — TO-BE Workflow & Architecture

## System Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        SLA SENTINEL SYSTEM FLOW                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐    ┌──────────┐  │
│  │  GEMINI CLI  │───>│  UiPath      │───>│  GEMINI 2.5  │───>│  EMAIL   │  │
│  │  (Build)     │    │  REFramework │    │  FLASH (Run) │    │  + EXCEL │  │
│  └──────────────┘    └──────────────┘    └──────────────┘    └──────────┘  │
│       │                     │                    │                  │        │
│  Coding Agent         Queue-Based          Runtime LLM        Escalation    │
│  scaffolds project    processing           reasoning           outputs      │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Detailed Process Flow

```
START
  │
  ▼
┌─────────────────────────────────────────┐
│  1. INITIALIZATION                       │
│  ─────────────────────────────────────  │
│  • Read Config.xlsx (3 sheets)           │
│    - Settings (endpoints, thresholds)    │
│    - SLA_Rules (carrier miss rates)      │
│    - Client_Tiers (Gold/Silver/Bronze)   │
│  • Build output DataTable (10 columns)   │
│  • Read Shipments.csv (6 shipments)      │
│  • Load items into Orchestrator Queue    │
└─────────────────────┬───────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────┐
│  2. GET TRANSACTION                      │
│  ─────────────────────────────────────  │
│  • Dequeue next item from                │
│    SLA_Sentinel_Queue (Shared folder)    │
│  • If no items → go to END              │
│  • If item exists → go to PROCESS       │
└─────────────────────┬───────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│  3. PROCESS TRANSACTION (per shipment)                           │
│  ─────────────────────────────────────────────────────────────  │
│                                                                  │
│  STEP 1: Extract fields from queue item                         │
│  ShipmentID, Client_ID, Origin, Destination, Carrier,           │
│  Category, Dispatch_DateTime, Expected_Delivery, Last_Scan      │
│                                                                  │
│  STEP 2: Calculate hours dynamically                            │
│  • Hours to SLA = (Expected_Delivery - Now).TotalHours          │
│  • Hours since scan = (Now - Last_Scan).TotalHours              │
│                                                                  │
│  STEP 3: Lookup enrichment from Config                          │
│  • Carrier historical miss rate (from SLA_Rules sheet)          │
│  • Client name, tier, account manager (from Client_Tiers)       │
│                                                                  │
│  STEP 4: Get API Key from Orchestrator Asset                    │
│                                                                  │
│  STEP 5: Call Gemini 2.5 Flash API                              │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │  System Prompt: Risk analyst persona with rules:         │    │
│  │  • Score 0-100% breach probability                       │    │
│  │  • Flag "degraded" confidence if scan gap > 24h          │    │
│  │  • Widen estimate +10-20% when data is stale             │    │
│  │  • Factor carrier miss rate > 20%                        │    │
│  │  • Escalation by tier: Gold→AM+Carrier, Silver→Ops+AM   │    │
│  │  • If hours_to_sla <= 0 → risk = 100% (breached)        │    │
│  │                                                           │    │
│  │  User Prompt: Full shipment context with all variables   │    │
│  │                                                           │    │
│  │  Returns structured JSON:                                 │    │
│  │  {risk_pct, confidence, confidence_note, escalate,        │    │
│  │   escalate_to, channel, urgency, recommended_action,      │    │
│  │   reason}                                                 │    │
│  └─────────────────────────────────────────────────────────┘    │
│                                                                  │
│  STEP 6: Parse response + Log result                            │
│  "[SHP-0441] Risk: 91% | CRITICAL | Confidence: DEGRADED"      │
│                                                                  │
│  STEP 7: Store result in output DataTable                       │
│                                                                  │
│  STEP 8: Escalation (if escalate = true)                        │
│  • Get email credentials from Orchestrator Assets               │
│  • Route to recipients by role (Switch):                        │
│    - ops_coordinator → ops email                                │
│    - account_manager → AM email                                 │
│    - carrier_relationship_lead → carrier email                  │
│  • Send Gmail via SMTP (port 587, SSL)                          │
│                                                                  │
│  STEP 9: Rate limit delay (8 seconds)                           │
│                                                                  │
│  STEP 10: Set Transaction Status = Successful                   │
│                                                                  │
└─────────────────────┬───────────────────────────────────────────┘
                      │
                      ▼ (loop back to GET TRANSACTION)
                      │
                      ▼ (when queue empty)
┌─────────────────────────────────────────┐
│  4. END PROCESS                          │
│  ─────────────────────────────────────  │
│  • Write output DataTable to Excel       │
│    (SLA_Sentinel_Report.xlsx)            │
│  • Columns: ShipmentID, Risk_Pct,       │
│    Confidence, Confidence_Note, Urgency, │
│    Escalate, Escalate_To, Channel,       │
│    Action, Reason                        │
└─────────────────────────────────────────┘
                      │
                      ▼
                     END
```

---

## Self-Healing Flow

```
NORMAL OPERATION
       │
       ▼ (config fault occurs)
┌──────────────────────────────────┐
│  Job Faults in Orchestrator       │
│  (e.g., bad API endpoint URL)     │
└──────────────────┬───────────────┘
                   │
                   ▼
┌──────────────────────────────────┐
│  Gemini CLI Diagnoses             │
│  • Reads Config.xlsx              │
│  • Reads Process.xaml             │
│  • Identifies root cause          │
│  • Patches INFRASTRUCTURE only    │
│  • Never modifies shipment data   │
└──────────────────┬───────────────┘
                   │
                   ▼
┌──────────────────────────────────┐
│  Re-run → Success                 │
│  Auditable fix in Config.xlsx     │
└──────────────────────────────────┘
```

---

## Four-Layer Architecture (Causal Chain)

```
┌─────────────────────────────────────────────────────────────────┐
│  LAYER 1: BUILD-TIME INTELLIGENCE (Gemini CLI)                   │
│  Scaffolds REFramework from natural language prompt              │
│  Remove this → manual RPA development, no agent story           │
└──────────────────────────────┬──────────────────────────────────┘
                               │ generates code that calls...
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│  LAYER 2: RUNTIME INTELLIGENCE (Gemini 2.5 Flash API)            │
│  Reasons per-transaction with epistemic awareness               │
│  Remove this → dumb rule engine, no intelligence at runtime     │
└──────────────────────────────┬──────────────────────────────────┘
                               │ output drives...
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│  LAYER 3: DYNAMIC ESCALATION (LLM output)                        │
│  Decides who/when/how to escalate based on reasoning            │
│  Remove this → risk scores with no action                       │
└──────────────────────────────┬──────────────────────────────────┘
                               │ when it breaks...
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│  LAYER 4: SELF-HEALING (Gemini CLI + uip diagnose)               │
│  Patches infrastructure, not data. Auditable. Reversible.       │
│  Remove this → fragile system that breaks on first change       │
└─────────────────────────────────────────────────────────────────┘
```

---

## UIP CLI Commands (Full Lifecycle)

### Environment Setup
```bash
npm install -g @google/gemini-cli          # Install coding agent
uip login                                   # Authenticate to UiPath Cloud
uip skills list                             # Verify UiPath skills installed
```

### Resource Provisioning
```bash
# Create processing queue
uip resource queues create "SLA_Sentinel_Queue" --folder-path "Shared" --max-retries 2

# Store secrets as Orchestrator Assets
uip resource assets create "GeminiFlash_APIKey" "API_KEY" --folder-path "Shared" --type Text
uip resource assets create "EscalationEmail_From" "email@gmail.com" --folder-path "Shared" --type Text
uip resource assets create "EscalationEmail_Password" "APP_PASSWORD" --folder-path "Shared" --type Text
```

### Build & Validate
```bash
uip rpa build                               # Compile project
uip rpa validate                            # Check for errors
uip rpa analyze                             # Best practice analysis
```

### Execute
```bash
uip rpa run --file-path "Main.xaml"         # Run automation
```

### Package & Deploy
```bash
uip rpa pack                                # Package into .nupkg
uip solution publish                        # Publish to Orchestrator feed
uip or processes list --folder-path "Shared" # Verify deployment
```

### Monitor & Manage
```bash
uip resource queues list --folder-path "Shared"        # List queues
uip resource queues get-stats --key "QUEUE_KEY"        # Queue statistics
uip resource assets list --folder-path "Shared"        # Verify assets
uip or folders list                                     # Check folder structure
```

---

## Technology Stack

| Component | Technology | Purpose |
|-----------|-----------|---------|
| Coding Agent | Gemini CLI | Scaffolds project, diagnoses faults, self-heals |
| Runtime LLM | Gemini 2.5 Flash API | Per-transaction risk reasoning |
| RPA Platform | UiPath Studio + REFramework | Queue-based transaction processing |
| Orchestration | UiPath Cloud Orchestrator | Queue, Assets, Job monitoring |
| CLI Tools | uip CLI | Build, run, deploy, manage resources |
| Email | Gmail SMTP (App Password) | Escalation notifications |
| Output | Excel (WriteRange) | Risk assessment report |

---

## Data Model

### Input: Shipments.csv
| Field | Example | Purpose |
|-------|---------|---------|
| ShipmentID | SHP-2026-0441 | Unique identifier |
| Client_ID | C001 | Links to Client_Tiers |
| Origin_City/Region | Chennai / South | Route start |
| Destination_City/Region | Delhi / North | Route end |
| Carrier | Delhivery | Links to SLA_Rules |
| Category | Pharma | Urgency weighting |
| Expected_Delivery_DateTime | 2026-05-25T06:00 | SLA deadline |
| Last_Scan_DateTime | 2026-05-21T14:00 | Data freshness signal |
| Last_Scan_Location | Hyderabad Hub | Distance estimation |

### Output: SLA_Sentinel_Report.xlsx
| Field | Example | Source |
|-------|---------|--------|
| ShipmentID | SHP-2026-0441 | Queue item |
| Risk_Pct | 91 | LLM output |
| Confidence | degraded | LLM output |
| Confidence_Note | "Widening by 15% due to 80h scan gap" | LLM output |
| Urgency | critical | LLM output |
| Escalate | TRUE | LLM output |
| Escalate_To | account_manager, carrier_lead | LLM output |
| Channel | email, teams | LLM output |
| Action | "Contact Delhivery ops desk immediately" | LLM output |
| Reason | "Gold pharma, 80h scan gap, 18% miss rate" | LLM output |

---

## Key Innovation: Degraded Confidence

When scan data is stale (>24 hours), the LLM:
1. Adds +10-20% to base risk estimate
2. Sets confidence = "degraded"
3. Explains WHY in confidence_note

**Example:** "Widening estimate by 15% due to 80-hour scan gap. Last known position 1400km from destination. Carrier has 18% miss rate on this lane."

This is epistemic awareness — the system knows what it doesn't know. No rule engine can produce this reasoning.
