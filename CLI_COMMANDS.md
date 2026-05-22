# SLA Sentinel — UIP CLI & Coding Agent Commands

## 1. Environment Setup

```bash
# Install Gemini CLI (coding agent)
npm install -g @google/gemini-cli

# Verify UiPath CLI
uip --version

# Authenticate to UiPath Cloud
uip login

# Verify logged-in user
uip user

# List installed UiPath skills
uip skills list
```

## 2. Orchestrator Resource Setup

```bash
# Create the processing queue
uip resource queues create "SLA_Sentinel_Queue" --folder-path "Shared" --max-retries 2 --description "SLA Sentinel - Shipment breach risk scoring queue"

# Store Gemini API key as Orchestrator Asset
uip resource assets create "GeminiFlash_APIKey" "YOUR_API_KEY_HERE" --folder-path "Shared" --type Text --description "Gemini Flash API key for runtime inference"

# Store Gmail credentials as Orchestrator Assets
uip resource assets create "EscalationEmail_From" "your-email@gmail.com" --folder-path "Shared" --type Text --description "Gmail address for escalation emails"
uip resource assets create "EscalationEmail_Password" "YOUR_APP_PASSWORD" --folder-path "Shared" --type Text --description "Gmail App Password for SMTP"
```

## 3. Project Build & Validation

```bash
# Build/compile the project
uip rpa build

# Validate project for errors
uip rpa validate

# Analyze project against best practices
uip rpa analyze
```

## 4. Execution

```bash
# Run the automation
uip rpa run --file-path "Main.xaml"

# Run with skip build (faster re-runs)
uip rpa run --file-path "Main.xaml" --skip-build
```

## 5. Coding Agent (Gemini CLI)

```bash
# Launch Gemini CLI inside UiPath Studio terminal
gemini

# Example prompts given to the agent:
# "Build a REFramework automation that scores shipments for SLA breach risk using Gemini Flash API"
# "Fix the validation error in Process.xaml"
# "The job faulted - diagnose and fix the issue"
```

## 6. Queue Management

```bash
# List queues
uip resource queues list --folder-path "Shared"

# Check queue statistics
uip resource queues get-stats --key "QUEUE_KEY"

# Delete queue (for clean re-runs)
uip resource queues delete "QUEUE_KEY"
```

## 7. Packaging & Deployment

```bash
# Pack project into .nupkg
uip rpa pack

# Publish to Orchestrator
uip rpa pack
# Then upload via Orchestrator UI or:
uip solution publish

# Deploy process to robot
uip or processes list --folder-path "Shared"
```

## 8. Troubleshooting

```bash
# Check Orchestrator folder structure
uip or folders list

# List assets to verify configuration
uip resource assets list --folder-path "Shared"

# Check queue item status
uip resource queues get-stats --key "QUEUE_KEY"
```
