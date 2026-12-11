# Start the whole demo: Sky Sync (the system of record) + n8n (the automation), with settings from .env
# Usage (PowerShell, in this folder):   .\start.ps1
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot

# defaults (override any of them in .env)
$env:SKYSYNC_URL = "http://127.0.0.1:8000"
$env:SKYSYNC_TOKEN = "demo-engineer"                 # the demo server's engineer session
$env:SKYSYNC_COMMANDER_TOKEN = "demo-commander"
$env:OLLAMA_URL = "http://127.0.0.1:11434"
$env:OLLAMA_MODEL = "qwen2.5:7b"
if (Test-Path "$here\.env") {
    Get-Content "$here\.env" | Where-Object { $_ -match '^\s*([A-Z_]+)\s*=\s*(.*)$' } | ForEach-Object {
        Set-Item -Path "env:$($Matches[1])" -Value $Matches[2].Trim()
    }
}
if (-not $env:TELEGRAM_COMMANDER_CHAT_ID) { $env:TELEGRAM_COMMANDER_CHAT_ID = $env:TELEGRAM_CHIEF_CHAT_ID }

# n8n settings: keep its data in this project, let workflows read the settings above
$env:N8N_USER_FOLDER = "$here\.n8n-data"
$env:N8N_BLOCK_ENV_ACCESS_IN_NODE = "false"
$env:N8N_DIAGNOSTICS_ENABLED = "false"
$env:N8N_PERSONALIZATION_ENABLED = "false"
$env:GENERIC_TIMEZONE = "Africa/Cairo"

# 1) Sky Sync demo server (https://github.com/salemyousry4-design/skysync-ai-demo)
if (-not $env:SKYSYNC_DIR) { $env:SKYSYNC_DIR = "$here\..\skysync-ai-demo" }
Start-Process python -ArgumentList "server.py", "--port", "8000" -WorkingDirectory $env:SKYSYNC_DIR -WindowStyle Minimized

# 2) the two workflows, then n8n (uses a global n8n if installed, otherwise npx)
function Invoke-N8n { if (Get-Command n8n -ErrorAction SilentlyContinue) { n8n @args } else { npx --yes n8n @args } }
Invoke-N8n import:workflow --separate --input="$here\workflows"
Invoke-N8n publish:workflow --id=FleetDefectReport01
Invoke-N8n publish:workflow --id=FleetDailySummary01
Invoke-N8n start
