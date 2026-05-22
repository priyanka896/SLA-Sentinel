# Gemini 3.5 Flash Runtime Prompt — Exact API Specification

This document defines the EXACT HTTP request structure used inside Process.xaml.
The UiPath robot sends this for EACH transaction item (shipment).

---

## API Endpoint

```
POST https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent?key={{API_KEY_FROM_ORCHESTRATOR_ASSET}}
Content-Type: application/json
```

---

## Request Body (EXACT structure — note `parts` is an ARRAY)

```json
{
  "system_instruction": {
    "parts": [
      {
        "text": "You are an SLA breach risk analyst for a logistics operations team. You receive shipment context and return a structured risk assessment as JSON.\n\nRules:\n1. Return ONLY valid JSON matching the schema. No markdown, no explanation outside JSON.\n2. risk_pct is your estimated probability (0-100) that this shipment will breach its SLA.\n3. If hours_since_last_scan > 24, set confidence to \"degraded\", add +10-20% to base estimate, and explain in confidence_note why you widened the estimate.\n4. If carrier historical miss rate > 20%, factor that into your base estimate.\n5. Category urgency: Pharma > Perishable > Electronics > Standard.\n6. Client tier escalation: Gold = account_manager + carrier_relationship_lead. Silver = ops_coordinator + account_manager. Bronze = ops_coordinator only.\n7. If hours_to_sla <= 0, the SLA is already breached — set risk_pct to 100.\n8. recommended_action must be specific and actionable.\n\nOutput JSON schema:\n{\"shipment_id\": \"string\", \"risk_pct\": number, \"confidence\": \"normal|degraded\", \"confidence_note\": \"string\", \"escalate\": boolean, \"escalate_to\": [\"ops_coordinator\"|\"account_manager\"|\"carrier_relationship_lead\"], \"channel\": [\"email\"|\"teams\"|\"manual_review\"], \"urgency\": \"critical|high|medium|low\", \"recommended_action\": \"string\", \"reason\": \"string (2-3 sentences)\"}"
      }
    ]
  },
  "contents": [
    {
      "parts": [
        {
          "text": "Assess SLA breach risk:\n\nShipment ID: SHP-2026-0441\nClient: PharmaCorp India (Tier: Gold)\nRoute: Chennai (South) → Delhi (North)\nCarrier: Delhivery\nCategory: Pharma\nHours remaining to SLA: 8.2\nHours since last scan: 54.1\nLast scan location: Hyderabad Hub\nCarrier historical miss rate: 18%\nSLA window: 72 hours"
        }
      ]
    }
  ],
  "generationConfig": {
    "temperature": 0.2,
    "topP": 0.8,
    "maxOutputTokens": 1024,
    "responseMimeType": "application/json"
  }
}
```

---

## CRITICAL FORMAT NOTES

1. `system_instruction.parts` is an **ARRAY** of objects: `"parts": [{"text": "..."}]`
   - NOT `"parts": {"text": "..."}` (this silently fails — system prompt gets ignored)
2. `contents[].parts` is also an **ARRAY**: `"parts": [{"text": "..."}]`
3. `responseMimeType: "application/json"` forces the model to return valid JSON only
4. API key goes in the URL query parameter, NOT in a header

---

## Response Structure

```json
{
  "candidates": [
    {
      "content": {
        "parts": [
          {
            "text": "{\"shipment_id\":\"SHP-2026-0441\",\"risk_pct\":91,...}"
          }
        ],
        "role": "model"
      },
      "finishReason": "STOP",
      "index": 0
    }
  ],
  "usageMetadata": {
    "promptTokenCount": 280,
    "candidatesTokenCount": 250,
    "totalTokenCount": 530
  }
}
```

**To extract the risk assessment:** Parse `candidates[0].content.parts[0].text` as JSON.

---

## Rate Limit Protection (Free Tier)

- **15 RPM** (requests per minute) — with 6 shipments + 4s delay = ~24s total, well within limit
- **1M tokens/day** — each call uses ~800 tokens total, 6 calls = ~4800 tokens, negligible
- **4-second delay** between calls in Process.xaml prevents burst throttling
- **RetryScope** (3 retries, 5s interval) catches transient 429 errors

---

## Expected Outputs for Each Demo Shipment

### SHP-2026-0441 — Gold Pharma, massive scan gap, near deadline
**Expected risk: ~91% | Confidence: degraded | Urgency: critical**
```json
{
  "shipment_id": "SHP-2026-0441",
  "risk_pct": 91,
  "confidence": "degraded",
  "confidence_note": "No scan data for 54+ hours. Last known position Hyderabad Hub — approximately 1400km from Delhi destination. Widening estimate by +18% due to extreme data staleness.",
  "escalate": true,
  "escalate_to": ["account_manager", "carrier_relationship_lead"],
  "channel": ["email", "teams", "manual_review"],
  "urgency": "critical",
  "recommended_action": "Immediately contact Delhivery operations desk for manual trace on SHP-2026-0441. Prepare client communication for PharmaCorp India. Initiate backup courier if no scan within 2 hours.",
  "reason": "Gold-tier pharma shipment with only ~8 hours to SLA deadline and no tracking update in 54+ hours. Delhivery has 18% miss rate on South→North lane. Combination of scan staleness, remaining distance, and pharma criticality makes breach near-certain."
}
```

### SHP-2026-0442 — Gold Perishable, moderate scan gap
**Expected risk: ~45-55% | Confidence: normal (scan gap ~27h, borderline) | Urgency: medium**

### SHP-2026-0443 — Silver Standard, healthy tracking
**Expected risk: ~15-25% | Confidence: normal | Urgency: low | No escalation**
```json
{
  "shipment_id": "SHP-2026-0443",
  "risk_pct": 22,
  "confidence": "normal",
  "confidence_note": "",
  "escalate": false,
  "escalate_to": [],
  "channel": [],
  "urgency": "low",
  "recommended_action": "No action required. Shipment tracking normally via BlueDart. Next scan expected within 6 hours at Bangalore sorting facility.",
  "reason": "Standard shipment with BlueDart (8% miss rate) showing healthy scan cadence. Last scanned recently at Pune Hub on expected route. Ample buffer remaining within SLA window."
}
```

### SHP-2026-0444 — Bronze Standard, SLA ALREADY BREACHED (deadline in the past)
**Expected risk: 100% | Confidence: degraded | Urgency: high**
```json
{
  "shipment_id": "SHP-2026-0444",
  "risk_pct": 100,
  "confidence": "degraded",
  "confidence_note": "SLA deadline has already passed (hours_to_sla is negative). Last scan was days ago — shipment may be lost or stuck at Raipur Depot.",
  "escalate": true,
  "escalate_to": ["ops_coordinator"],
  "channel": ["email"],
  "urgency": "high",
  "recommended_action": "File formal trace request with DTDC for SHP-2026-0444. Investigate if shipment is stuck at Raipur customs/depot. Notify TextileHub of confirmed breach with revised ETA once trace confirms location.",
  "reason": "SLA has already been breached — deadline was May 18. DTDC has 31% miss rate on East→West lane. Last scan days ago at Raipur Depot suggests shipment is stalled or lost. Bronze tier — single ops escalation sufficient."
}
```

### SHP-2026-0445 — Silver Electronics, good tracking
**Expected risk: ~20-30% | Confidence: normal | Urgency: low | No escalation**

### SHP-2026-0446 — Gold Pharma, large scan gap, XpressBees (high miss rate)
**Expected risk: ~75-82% | Confidence: degraded | Urgency: high**
```json
{
  "shipment_id": "SHP-2026-0446",
  "risk_pct": 78,
  "confidence": "degraded",
  "confidence_note": "No scan data for 49+ hours. XpressBees North→East lane has 27% historical miss rate. Widening estimate by +15% due to combined data staleness and carrier reliability concerns.",
  "escalate": true,
  "escalate_to": ["account_manager", "carrier_relationship_lead"],
  "channel": ["email", "teams"],
  "urgency": "high",
  "recommended_action": "Escalate to XpressBees regional manager for Patna→Guwahati leg status. Alert GreenChem Labs account manager of potential delay. Pharma cold-chain integrity may be compromised if shipment is stationary.",
  "reason": "Gold-tier pharma shipment with 49-hour scan gap and carrier with 27% miss rate on this lane. Last known position (Patna) is still significant distance from Guwahati. Cold-chain pharma adds urgency — stationary shipment risks temperature excursion."
}
```

---

## UiPath Variable Mapping for HTTP Body Construction

In Process.xaml, build the request body using String.Format or string concatenation:

```
str_RequestBody = "{""system_instruction"":{""parts"":[{""text"":""" + str_SystemPrompt.Replace("""", "\""") + """}]},""contents"":[{""parts"":[{""text"":""" + str_UserPrompt.Replace("""", "\""") + """}]}],""generationConfig"":{""temperature"":0.2,""topP"":0.8,""maxOutputTokens"":1024,""responseMimeType"":""application/json""}}"
```

Or preferably, use Newtonsoft.Json JObject construction for cleaner code.
