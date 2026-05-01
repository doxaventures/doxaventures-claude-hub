<#
.SYNOPSIS
    Remove everything installed by doxaventures-claude-hub.

.DESCRIPTION
    Deletes ~/.claude/agents and ~/.claude/skills (only the items installed by
    this hub) and the local cache. Project-level .claude/ folders inside your
    project repos are NOT touched.
#>

[CmdletBinding()]
param([switch]$Force)

$ClaudeHome = Join-Path $HOME '.claude'
$AgentsDir  = Join-Path $ClaudeHome 'agents'
$SkillsDir  = Join-Path $ClaudeHome 'skills'
$CacheDir   = Join-Path $PSScriptRoot '.cache'

Write-Host "This will remove:" -ForegroundColor Yellow
Write-Host "  $AgentsDir"
Write-Host "  $SkillsDir"
Write-Host "  $CacheDir"
Write-Host ""
Write-Host "Project-local .claude/ folders inside your project repos will NOT be touched."
Write-Host ""

if (-not $Force) {
    $resp = Read-Host "Type 'yes' to confirm"
    if ($resp -ne 'yes') {
        Write-Host "Aborted."
        exit 0
    }
}

foreach ($d in @($AgentsDir, $SkillsDir, $CacheDir)) {
    if (Test-Path $d) {
        Write-Host "removing $d ..."
        Remove-Item $d -Recurse -Force
    }
}

Write-Host "Done." -ForegroundColor Green
Write-Host "Note: ~/.claude itself was left in place in case you have other config there."
