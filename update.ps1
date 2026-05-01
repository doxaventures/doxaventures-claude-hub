<#
.SYNOPSIS
    Update all installed agents and skills by re-running install.

.DESCRIPTION
    Pulls the latest from each source repo and re-syncs ~/.claude/agents and
    ~/.claude/skills. This is just a thin wrapper around install.ps1.
#>

[CmdletBinding()]
param([switch]$DryRun)

$installScript = Join-Path $PSScriptRoot 'install.ps1'
if (-not (Test-Path $installScript)) {
    Write-Host "install.ps1 not found next to this script" -ForegroundColor Red
    exit 1
}

if ($DryRun) {
    & $installScript -DryRun
} else {
    & $installScript -Force
}
