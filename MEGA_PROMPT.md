# MEGA PROMPT — Paste This Into Gemini CLI

This is the ONE prompt that builds the entire SLA-Sentinel project correctly on first try.
All lessons from debugging are baked in.

---

## Instructions

1. Open UiPath Studio with a new blank process named "SLA-Sentinel" (Windows, VB)
2. Open Terminal → type `gemini`
3. Paste everything between the ``` markers below
4. Allow all file edits and shell commands (select "Allow for this session")

---

## The Prompt

```
Build a complete UiPath REFramework automation project called "SLA-Sentinel". This prompt is FULLY SELF-CONTAINED. Follow every specification EXACTLY. Do not deviate or hallucinate any structure.

═══════════════════════════════════════════════════════════════════════
CRITICAL RULES (read these FIRST — violations cause runtime failures)
═══════════════════════════════════════════════════════════════════════

1. ALL Orchestrator activities (BulkAddQueueItems, GetQueueItem, SetTransactionStatus, GetRobotAsset) MUST have FolderPath="Shared" set as an attribute.

2. The HTTP Request (HttpClient) activity MUST have BodyFormat="application/json" as an attribute. NOT application/xml.

3. In ANY VB string expression inside XAML that contains < or > characters, you MUST use XML entities: &lt; for < and &gt; for >. The arrow → must be written as "to". The em-dash — must be written as "-".

4. The ForEach iterating JToken must use fully qualified type: x:TypeArguments="njl:JToken" where njl is declared as xmlns:njl="clr-namespace:Newtonsoft.Json.Linq;assembly=Newtonsoft.Json"

5. RetryScope MUST NOT have a Condition property. It retries on any exception automatically. Do not add <ui:RetryScope.Condition> at all.

6. API key comes from Orchestrator Asset via GetRobotAsset activity (AssetName="GeminiFlash_APIKey", FolderPath="Shared"). NEVER put the API key in Config.xlsx or any file.

7. maxOutputTokens in the Gemini API request body MUST be 16384 (not 1024 or 8192). Also include "thinkingConfig":{"thinkingBudget":0} in generationConfig to disable thinking and prevent token waste.

8. The generationConfig JSON must be: {"temperature":0.2,"topP":0.8,"maxOutputTokens":16384,"responseMimeType":"application/json","thinkingConfig":{"thinkingBudget":0}}

═══════════════════════════════════════════════════════════════════════
PROJECT STRUCTURE — Standard REFramework State Machine
═══════════════════════════════════════════════════════════════════════

Main.xaml — StateMachine with states:
- Initialization: TryCatch → Invoke InitAllSettings.xaml, Invoke InitAllApplications.xaml
- Get Transaction: Invoke GetTransactionData.xaml
- Process: TryCatch → Invoke Process.xaml
- End: Invoke CloseAllApplications.xaml

Variables in StateMachine: Config (Dictionary(Of String, Object)), TransactionItem (QueueItem), SystemError (Exception)

Transitions:
- Init → Get Transaction (if SystemError Is Nothing)
- Init → End (if SystemError IsNot Nothing)
- Get Transaction → Process (if TransactionItem IsNot Nothing)
- Get Transaction → End (if TransactionItem Is Nothing)
- Process → Get Transaction (always, loop back)

In the Init TryCatch Catch block: Log Error "Init failed: " + exception.Message, then set SystemError = exception.

In the Process TryCatch Catch block: SetTransactionStatus Failed with Reason=exception.Message, FolderPath="Shared".

The InvokeWorkflowFile for InitAllSettings must pass: in_ConfigFile = "Data\Config.xlsx" (as a plain string literal, NOT in square brackets).

═══════════════════════════════════════════════════════════════════════
Framework\InitAllSettings.xaml
═══════════════════════════════════════════════════════════════════════

Arguments: in_ConfigFile (InArgument String), out_Config (OutArgument Dictionary(Of String, Object))
Variables: dt_Settings, dt_SlaRules, dt_ClientTiers (all DataTable)

Sequence:
1. Log Info: "InitAllSettings starting, reading: " + in_ConfigFile
2. Assign out_Config = New Dictionary(Of String, Object)
3. ReadRange — WorkbookPath=[in_ConfigFile], SheetName="Settings", AddHeaders=True, Output=dt_Settings
4. ReadRange — WorkbookPath=[in_ConfigFile], SheetName="SLA_Rules", AddHeaders=True, Output=dt_SlaRules
5. ReadRange — WorkbookPath=[in_ConfigFile], SheetName="Client_Tiers", AddHeaders=True, Output=dt_ClientTiers
6. ForEachRow in dt_Settings: If Not String.IsNullOrWhiteSpace(Row("Name").ToString.Trim) Then out_Config(Row("Name").ToString.Trim) = Row("Value")
7. Assign out_Config("SLA_Rules") = dt_SlaRules
8. Assign out_Config("Client_Tiers") = dt_ClientTiers
9. Log Info: "Config populated with " + out_Config.Count.ToString + " keys"

═══════════════════════════════════════════════════════════════════════
Framework\InitAllApplications.xaml
═══════════════════════════════════════════════════════════════════════

Arguments: in_Config (InArgument Dictionary(Of String, Object))
Variables: dt_Shipments (DataTable), dt_Output (DataTable)

Sequence:
1. Log Info: "InitAllApplications started"
2. BuildDataTable dt_Output with columns: ShipmentID (String), Risk_Pct (Double), Confidence (String), Confidence_Note (String), Urgency (String), Escalate (Boolean), Escalate_To (String), Channel (String), Action (String), Reason (String)
3. Assign in_Config("dt_Output") = dt_Output
4. Log Info: "Output DT built"
5. ReadCsvFile — FilePath="Data\Shipments.csv", Delimiter=Comma, Output=dt_Shipments
6. TryCatch:
   Try: BulkAddQueueItems — QueueName=[in_Config("OrchestratorQueueName").ToString], DataTable=[dt_Shipments], FolderPath="Shared"
        Log Info: "Queue items added"
   Catch Exception: Log Warn: "Queue load warning: " + exception.Message

═══════════════════════════════════════════════════════════════════════
Framework\GetTransactionData.xaml
═══════════════════════════════════════════════════════════════════════

Arguments: in_Config (InArgument Dictionary(Of String, Object)), out_TransactionItem (OutArgument QueueItem)

Sequence:
1. GetQueueItem — QueueType=[in_Config("OrchestratorQueueName").ToString], TransactionItem=[out_TransactionItem], FolderPath="Shared"

═══════════════════════════════════════════════════════════════════════
Framework\Process.xaml — THE CORE (most important file)
═══════════════════════════════════════════════════════════════════════

Arguments: in_TransactionItem (InArgument QueueItem), in_Config (InArgument Dictionary(Of String, Object))

Variables (all at top Sequence level):
- str_ShipmentID, str_ClientID, str_OriginCity, str_OriginRegion, str_DestCity, str_DestRegion, str_Carrier, str_Category, str_DispatchDT, str_ExpectedDT, str_LastScanDT, str_LastScanLocation (all String)
- dbl_HoursToSLA, dbl_HoursSinceLastScan (Double)
- dt_SlaRules, dt_ClientTiers, dt_OutputTemp (DataTable)
- str_ClientName, str_ClientTier (String)
- int_MissRate, int_SlaHours (Int32)
- str_RequestBody, str_ResponseContent, str_APIKey, str_EmailFrom, str_EmailPassword (String)
- int_Status (Int32)
- json_Response, json_Result (Newtonsoft.Json.Linq.JObject)

STEP 1 — Extract fields from QueueItem:
Each field: str_X = in_TransactionItem.SpecificContent("ColumnName").ToString

STEP 2 — Calculate hours:
- dbl_HoursToSLA = (DateTime.Parse(str_ExpectedDT) - DateTime.Now).TotalHours
- dbl_HoursSinceLastScan = (DateTime.Now - DateTime.Parse(str_LastScanDT)).TotalHours

STEP 3 — Lookups:
- dt_SlaRules = DirectCast(in_Config("SLA_Rules"), DataTable)
- dt_ClientTiers = DirectCast(in_Config("Client_Tiers"), DataTable)
- int_MissRate = CInt(dt_SlaRules.AsEnumerable().First(Function(r) r("Carrier").ToString=str_Carrier And r("Origin_Region").ToString=str_OriginRegion And r("Destination_Region").ToString=str_DestRegion)("Historical_MissRate_Pct"))
- int_SlaHours = CInt(same query but column "SLA_Hours")
- str_ClientName = dt_ClientTiers.AsEnumerable().First(Function(r) r("Client_ID").ToString=str_ClientID)("Client_Name").ToString
- str_ClientTier = same query but column "Tier"

STEP 4 — Get API Key:
- GetRobotAsset: AssetName=[in_Config("GeminiFlash_APIKey_AssetName").ToString], FolderPath="Shared", Output=str_APIKey

STEP 5 — Build Request Body:
Use String.Format with the FULL system prompt. The system prompt text (INSIDE the JSON string) must have all < replaced with &gt; and all > replaced with &gt; and <= replaced with &lt;= IN THE XAML SOURCE (because XAML is XML). But inside the actual string VALUE that gets sent to the API, these will render as normal < and > characters.

The request body JSON structure:
{"system_instruction":{"parts":[{"text":"SYSTEM_PROMPT_HERE"}]},"contents":[{"parts":[{"text":"USER_PROMPT_HERE"}]}],"generationConfig":{"temperature":0.2,"topP":0.8,"maxOutputTokens":16384,"responseMimeType":"application/json","thinkingConfig":{"thinkingBudget":0}}}

System prompt content (escape < > for XAML):
You are an SLA breach risk analyst for a logistics operations team. You receive shipment context and return a structured risk assessment as JSON.

Rules:
1. Return ONLY valid JSON matching the schema. No markdown, no explanation outside JSON.
2. risk_pct is your estimated probability (0-100) that this shipment will breach its SLA.
3. If hours_since_last_scan > 24, set confidence to "degraded", add +10-20% to base estimate, and explain in confidence_note why you widened the estimate.
4. If carrier historical miss rate > 20%, factor that into your base estimate.
5. Category urgency: Pharma > Perishable > Electronics > Standard.
6. Client tier escalation: Gold = account_manager + carrier_relationship_lead. Silver = ops_coordinator + account_manager. Bronze = ops_coordinator only.
7. If hours_to_sla <= 0, the SLA is already breached - set risk_pct to 100.
8. recommended_action must be specific and actionable.

Output JSON schema:
{"shipment_id": "string", "risk_pct": number, "confidence": "normal|degraded", "confidence_note": "string", "escalate": boolean, "escalate_to": ["ops_coordinator"|"account_manager"|"carrier_relationship_lead"], "channel": ["email"|"teams"|"manual_review"], "urgency": "critical|high|medium|low", "recommended_action": "string", "reason": "string (2-3 sentences)"}

User prompt (with String.Format placeholders {0} through {13}):
Assess SLA breach risk:\n\nShipment ID: {0}\nClient: {1} (Tier: {2})\nRoute: {3} ({4}) to {5} ({6})\nCarrier: {7}\nCategory: {8}\nHours remaining to SLA: {9:F2}\nHours since last scan: {10:F2}\nLast scan location: {11}\nCarrier historical miss rate: {12}%\nSLA window: {13} hours

Format arguments: str_ShipmentID, str_ClientName, str_ClientTier, str_OriginCity, str_OriginRegion, str_DestCity, str_DestRegion, str_Carrier, str_Category, dbl_HoursToSLA, dbl_HoursSinceLastScan, str_LastScanLocation, int_MissRate, int_SlaHours

STEP 6 — HTTP Request (inside RetryScope):
- RetryScope: NumberOfRetries="3", RetryInterval="00:00:05". NO Condition property.
- Inside: HttpClient activity with:
  - Method="POST"
  - EndPoint=[in_Config("GeminiFlash_Endpoint").ToString + "?key=" + str_APIKey]
  - Body=[str_RequestBody]
  - BodyFormat="application/json"
  - Result=[str_ResponseContent]
  - StatusCode=[int_Status]
  - TimeoutMS="30000"
  - Headers: Content-Type = application/json

STEP 7 — Parse Response:
- DeserializeJson into json_Response
- Assign json_Result = JObject.Parse(json_Response("candidates")(0)("content")("parts")(0)("text").ToString)

STEP 8 — Log Result:
- Log Info: String.Format("[{0}] Risk: {1}% | {2} | Confidence: {3} | Escalate: {4}", str_ShipmentID, json_Result("risk_pct").ToString, json_Result("urgency").ToString.ToUpper, json_Result("confidence").ToString.ToUpper, json_Result("escalate").ToString)

STEP 9 — Store Result:
- dt_OutputTemp = DirectCast(in_Config("dt_Output"), DataTable)
- AddDataRow to dt_OutputTemp: New Object() {str_ShipmentID, CDbl(json_Result("risk_pct")), json_Result("confidence").ToString, json_Result("confidence_note").ToString, json_Result("urgency").ToString, CBool(json_Result("escalate")), json_Result("escalate_to").ToString, json_Result("channel").ToString, json_Result("recommended_action").ToString, json_Result("reason").ToString}

STEP 10 — Escalation (inside If CBool(json_Result("escalate"))):
- GetRobotAsset: AssetName="EscalationEmail_From", FolderPath="Shared", Output=str_EmailFrom
- GetRobotAsset: AssetName="EscalationEmail_Password", FolderPath="Shared", Output=str_EmailPassword
- ForEach role In DirectCast(json_Result("escalate_to"), Newtonsoft.Json.Linq.JArray) (type: njl:JToken)
  - Variable str_EmailTo (String) inside ForEach body
  - Switch on role.ToString:
    - "ops_coordinator": str_EmailTo = in_Config("EscalationEmail_Ops").ToString
    - "account_manager": str_EmailTo = in_Config("EscalationEmail_AccountMgr").ToString
    - "carrier_relationship_lead": str_EmailTo = in_Config("EscalationEmail_CarrierLead").ToString
    - Default: str_EmailTo = ""
  - If Not String.IsNullOrEmpty(str_EmailTo):
    - SendMail: Server="smtp.gmail.com", Port=587, EnableSSL=True, Email=[str_EmailFrom], Password=[str_EmailPassword], To=[str_EmailTo], Subject=String.Format("[SLA SENTINEL] {0} - {1}", json_Result("urgency").ToString, str_ShipmentID), Body=String.Format("Risk: {0}%. Reason: {1}", json_Result("risk_pct").ToString, json_Result("reason").ToString)

STEP 11 — Delay 4 seconds (rate limit protection):
- Delay Duration="00:00:04"

STEP 12 — Set Transaction Status:
- SetTransactionStatus: Status="Successful", TransactionItem=[in_TransactionItem], FolderPath="Shared"

═══════════════════════════════════════════════════════════════════════
Framework\CloseAllApplications.xaml
═══════════════════════════════════════════════════════════════════════

Arguments: in_Config (InArgument Dictionary(Of String, Object))

Sequence:
1. If in_Config IsNot Nothing And in_Config.ContainsKey("dt_Output") And DirectCast(in_Config("dt_Output"), DataTable) IsNot Nothing:
   Then: WriteRange — WorkbookPath=[Environment.ExpandEnvironmentVariables(in_Config("ExcelReport_OutputPath").ToString)], SheetName="Report", DataTable=[DirectCast(in_Config("dt_Output"), DataTable)], AddHeaders=True
   Else: Log Warn "No output data to write."

═══════════════════════════════════════════════════════════════════════
Data\Config.xlsx — THREE SHEETS
═══════════════════════════════════════════════════════════════════════

Sheet "Settings" (columns: Name, Value):
- OrchestratorQueueName = SLA_Sentinel_Queue
- MaxRetryNumber = 2
- LogLevel = Info
- CarrierAPI_Endpoint = https://api.carrier-track.example.com/v2/scans
- CarrierAPI_Timeout_ms = 5000
- GeminiFlash_Endpoint = https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent
- GeminiFlash_APIKey_AssetName = GeminiFlash_APIKey
- EscalationEmail_Ops = priyankag82k@gmail.com
- EscalationEmail_AccountMgr = priyankag82k@gmail.com
- EscalationEmail_CarrierLead = priyankag82k@gmail.com
- TeamsWebhook_URL = https://outlook.office.com/webhook/placeholder
- ExcelReport_OutputPath = %USERPROFILE%\Desktop\SLA_Sentinel_Report.xlsx
- RiskThreshold_High = 70
- RiskThreshold_Medium = 40

Sheet "SLA_Rules" (columns: Carrier, Origin_Region, Destination_Region, SLA_Hours, Historical_MissRate_Pct):
- Delhivery, South, North, 72, 18
- Delhivery, West, East, 96, 23
- BlueDart, North, South, 48, 8
- DTDC, East, West, 120, 31
- Ecom Express, South, West, 60, 14
- XpressBees, North, East, 84, 27

Sheet "Client_Tiers" (columns: Client_ID, Client_Name, Tier, Account_Manager):
- C001, PharmaCorp India, Gold, Rajesh Menon
- C002, FreshBasket Foods, Gold, Priya Sharma
- C003, AutoParts Direct, Silver, Vikram Patel
- C004, TextileHub, Bronze, Anita Desai
- C005, ElectroMart, Silver, Suresh Kumar
- C006, GreenChem Labs, Gold, Deepa Nair

═══════════════════════════════════════════════════════════════════════
Data\Shipments.csv
═══════════════════════════════════════════════════════════════════════

ShipmentID,Client_ID,Origin_City,Origin_Region,Destination_City,Destination_Region,Carrier,Category,Dispatch_DateTime,Expected_Delivery_DateTime,Last_Scan_DateTime,Last_Scan_Location
SHP-2026-0441,C001,Chennai,South,Delhi,North,Delhivery,Pharma,2026-05-21T06:00:00,2026-05-25T06:00:00,2026-05-21T14:00:00,Hyderabad Hub
SHP-2026-0442,C002,Mumbai,West,Kolkata,East,Delhivery,Perishable,2026-05-20T14:00:00,2026-05-25T18:00:00,2026-05-23T19:00:00,Nagpur Transit
SHP-2026-0443,C003,Delhi,North,Bangalore,South,BlueDart,Standard,2026-05-23T08:00:00,2026-05-26T08:00:00,2026-05-24T22:00:00,Pune Hub
SHP-2026-0444,C004,Kolkata,East,Ahmedabad,West,DTDC,Standard,2026-05-14T10:00:00,2026-05-18T10:00:00,2026-05-15T16:00:00,Raipur Depot
SHP-2026-0445,C005,Chennai,South,Mumbai,West,Ecom Express,Electronics,2026-05-22T12:00:00,2026-05-26T00:00:00,2026-05-24T08:00:00,Hubli Sorting
SHP-2026-0446,C006,Delhi,North,Guwahati,East,XpressBees,Pharma,2026-05-21T09:00:00,2026-05-25T21:00:00,2026-05-22T08:00:00,Patna Warehouse

═══════════════════════════════════════════════════════════════════════
DEPENDENCIES (project.json)
═══════════════════════════════════════════════════════════════════════

Ensure these packages are in project.json dependencies:
- UiPath.System.Activities: [24.10.4]
- UiPath.Excel.Activities: [2.23.4]
- UiPath.Mail.Activities: [1.23.1]
- UiPath.WebAPI.Activities: [1.21.1]

═══════════════════════════════════════════════════════════════════════
NAMESPACES & REFERENCES (must be in every XAML that uses them)
═══════════════════════════════════════════════════════════════════════

Process.xaml needs these namespaces:
- Newtonsoft.Json, Newtonsoft.Json.Linq, System, System.Activities, System.Collections, System.Collections.Generic, System.Data, System.Linq, UiPath.Core, UiPath.Core.Activities, UiPath.Web.Activities, UiPath.Mail.Activities

Process.xaml needs xmlns:njl="clr-namespace:Newtonsoft.Json.Linq;assembly=Newtonsoft.Json" for JObject/JToken/JArray types.

All XAML files that use DataTable need: System.Data namespace and System.Data.Common + System.Data.DataSetExtensions assembly references.

═══════════════════════════════════════════════════════════════════════
FINAL VERIFICATION
═══════════════════════════════════════════════════════════════════════

After building all files, run: uip build
Verify: 0 errors, 0 warnings.
If there are XML escaping errors, fix them (replace < with &lt; and > with &gt; in string content within XAML attributes).
If there are missing namespace errors, add the namespace to the XAML file's NamespacesForImplementation list.
Run uip build again until clean.
```
