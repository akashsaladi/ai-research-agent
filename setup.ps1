# Sets up the research tools for Claude Code and Codex on Windows.
# Safe to run again: it updates what is already there. It never signs in to a website.
#   powershell -ExecutionPolicy Bypass -File .\setup.ps1

$ErrorActionPreference = 'Stop'
$AgentReach = 'https://github.com/Panniantong/Agent-Reach/releases/latest/download/agent-reach.zip'
$failed = @()

function Test-Tool($name) { [bool](Get-Command $name -ErrorAction SilentlyContinue) }
function Update-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + "$env:USERPROFILE\.local\bin"
}
function Invoke-Step($title, [scriptblock]$what) {
    Write-Host "`n== $title" -ForegroundColor Cyan
    # Programs write notes to stderr, which Windows PowerShell would take for errors.
    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = 0
    try { & $what } catch { Write-Host $_ -ForegroundColor Red; $global:LASTEXITCODE = 1 }
    if ($global:LASTEXITCODE -ne 0) { Write-Host "FAILED: $title" -ForegroundColor Red; $script:failed += $title }
}
function Install-WithWinget($command, $id) {
    if (Test-Tool $command) { return }
    if (-not (Test-Tool winget)) { throw "$command is missing and winget is not available. Install $command by hand, then run this again." }
    Invoke-Step "Installing $command" { winget install --id $id -e --accept-source-agreements --accept-package-agreements }
    Update-Path
    if (-not (Test-Tool $command)) { throw "$command was installed but is not found yet. Open a new terminal and run this again." }
}

Install-WithWinget git Git.Git
Install-WithWinget node OpenJS.NodeJS.LTS
Install-WithWinget uv astral-sh.uv

$node = [version]((node --version).TrimStart('v'))
if ($node -lt [version]'20.18.1') { throw "Node.js $node is too old. OpenCLI needs 20.18.1 or newer: winget upgrade OpenJS.NodeJS.LTS" }

# Agent Reach speaks Chinese unless it is told otherwise.
[Environment]::SetEnvironmentVariable('AGENT_REACH_LANG', 'en', 'User')
$env:AGENT_REACH_LANG = 'en'
# Last30Days would otherwise offer to star its repository with your GitHub login.
[Environment]::SetEnvironmentVariable('LAST30DAYS_NO_STAR_PROMPT', '1', 'User')
$env:PYTHONUTF8 = '1'

# Last30Days needs 3.12 or newer. uv keeps it apart from any Python you already have.
Invoke-Step 'Python 3.12 for Last30Days' { uv python install 3.12 }

Invoke-Step 'OpenCLI' { npm install -g '@jackwener/opencli' }

if (Test-Tool agent-reach) {
    Invoke-Step 'Agent Reach (update)' { agent-reach update }
} else {
    # Not from PyPI: the package of that name there is somebody else's.
    Invoke-Step 'Agent Reach' { uv tool install $AgentReach }
    Update-Path
}
Invoke-Step 'Agent Reach channels without a login' { agent-reach setup --text }

# Only the skills for reading. The others write or repair site adapters.
Invoke-Step 'OpenCLI skills' { npx -y skills add jackwener/opencli -g -a claude-code -a codex -s opencli-usage -s opencli-browser -y }
Invoke-Step 'Last30Days skill' { npx -y skills add mvanhorn/last30days-skill -g -a claude-code -a codex -y }

Invoke-Step 'internet-research skill' {
    foreach ($root in "$env:USERPROFILE\.claude\skills", "$env:USERPROFILE\.agents\skills") {
        New-Item -ItemType Directory -Force "$root\internet-research" | Out-Null
        Copy-Item "$PSScriptRoot\skills\internet-research\SKILL.md" "$root\internet-research\SKILL.md" -Force
        Write-Host "  $root\internet-research"
    }
}

Write-Host ''
if ($failed) {
    Write-Host "Not finished. These steps failed: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host 'Done. Restart Claude Code and Codex, then run: node check.mjs' -ForegroundColor Green
