<#
.SYNOPSIS
    Install all Claude Code agents and skills from configured source repos.

.DESCRIPTION
    Reads sources.conf and clones/updates each source repo into a local cache,
    then installs agents to ~/.claude/agents/ and skills to ~/.claude/skills/.
    For gstack-type sources, runs the source repo's own setup script.

.EXAMPLE
    .\install.ps1
    .\install.ps1 -Force        # overwrite existing files without prompting
    .\install.ps1 -DryRun       # show what would happen, don't change anything
#>

[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$env:GIT_REDIRECT_STDERR = '2>&1'

# ---- paths ----
$HubRoot       = $PSScriptRoot
$SourcesFile   = Join-Path $HubRoot 'sources.conf'
$CacheDir      = Join-Path $HubRoot '.cache'
$ClaudeHome    = Join-Path $HOME '.claude'
$AgentsDir     = Join-Path $ClaudeHome 'agents'
$SkillsDir     = Join-Path $ClaudeHome 'skills'
$LogFile       = Join-Path $HubRoot 'install.log'

# ---- helpers ----
function Write-Step    { param($msg) Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok      { param($msg) Write-Host "    [ok] $msg" -ForegroundColor Green }
function Write-Warn    { param($msg) Write-Host "    [!]  $msg" -ForegroundColor Yellow }
function Write-Err     { param($msg) Write-Host "    [x]  $msg" -ForegroundColor Red }

function Write-Log {
    param($msg)
    "$([DateTime]::Now.ToString('s'))  $msg" | Add-Content -Path $LogFile
}

function Test-Command {
    param($name)
    $null = Get-Command $name -ErrorAction SilentlyContinue
    return $?
}

function Invoke-Action {
    param([scriptblock]$Action, [string]$Description)
    Write-Log $Description
    if ($DryRun) {
        Write-Host "    [dry-run] $Description" -ForegroundColor DarkGray
    } else {
        & $Action
    }
}

# ---- preflight ----
Write-Step "doxaventures-claude-hub installer"
Write-Host "    log: $LogFile"
Write-Host ""

if (-not (Test-Command git)) {
    Write-Err "git is not on PATH. Install from https://git-scm.com/download/win and re-run."
    exit 1
}
Write-Ok "git found: $(git --version)"

# Warn (don't fail) if Claude Code's required shell isn't present.
$bashPath = $null
foreach ($cand in @(
    'C:\Program Files\Git\bin\bash.exe',
    'C:\Program Files (x86)\Git\bin\bash.exe',
    "$env:LOCALAPPDATA\Programs\Git\bin\bash.exe"
)) {
    if (Test-Path $cand) { $bashPath = $cand; break }
}
if (-not $bashPath -and -not (Test-Command bash)) {
    Write-Warn "Git Bash not found. The installer doesn't need it, but Claude Code does."
    Write-Warn "Install Git for Windows (includes Git Bash): https://git-scm.com/download/win"
} else {
    Write-Ok "bash found (needed by Claude Code)"
}

if (-not (Test-Path $SourcesFile)) {
    Write-Err "sources.conf not found at $SourcesFile"
    exit 1
}

# ---- prep directories ----
Write-Step "Preparing directories"
foreach ($d in @($ClaudeHome, $AgentsDir, $SkillsDir, $CacheDir)) {
    if (-not (Test-Path $d)) {
        Invoke-Action { New-Item -ItemType Directory -Path $d -Force | Out-Null } "mkdir $d"
        Write-Ok "created $d"
    } else {
        Write-Ok "exists  $d"
    }
}

# ---- read sources ----
$sources = @()
foreach ($line in Get-Content $SourcesFile) {
    $trim = $line.Trim()
    if (-not $trim -or $trim.StartsWith('#')) { continue }
    $parts = $trim -split '\|'
    if ($parts.Count -ne 4) {
        Write-Warn "skipping malformed line: $trim"
        continue
    }
    $sources += [pscustomobject]@{
        Type   = $parts[0].Trim()
        Name   = $parts[1].Trim()
        Url    = $parts[2].Trim()
        Branch = $parts[3].Trim()
    }
}

if ($sources.Count -eq 0) {
    Write-Err "no sources configured in sources.conf"
    exit 1
}

Write-Step "Found $($sources.Count) source(s) to process"
$sources | Format-Table -AutoSize

# ---- process each source ----
$installed = @()
$skipped   = @()

foreach ($src in $sources) {
    Write-Step "[$($src.Type)] $($src.Name)"
    $repoCache = Join-Path $CacheDir $src.Name

    # clone or pull
    if (Test-Path (Join-Path $repoCache '.git')) {
        Invoke-Action {
            Push-Location $repoCache
            git fetch --quiet origin $src.Branch 2>&1 | Out-Null
            git reset --hard "origin/$($src.Branch)" --quiet 2>&1 | Out-Null
            Pop-Location
        } "git pull $($src.Name)"
        Write-Ok "updated cache"
    } else {
        Invoke-Action {
            git clone --depth 1 --branch $src.Branch $src.Url $repoCache 2>&1 | Out-Null
        } "git clone $($src.Url) -> $repoCache"
        if (-not $DryRun -and -not (Test-Path $repoCache)) {
            Write-Err "clone failed for $($src.Name)"
            $skipped += $src.Name
            continue
        }
        Write-Ok "cloned"
    }

    # install based on type
    switch ($src.Type) {

        'agents' {
            # Copy every .md file (preserving subdir structure) into ~/.claude/agents/
            # Skip top-level docs like README, LICENSE, CONTRIBUTING.
            $skipNames = @('README.md','LICENSE','LICENSE.md','CONTRIBUTING.md','SECURITY.md','CONTRIBUTING_zh-CN.md','CHANGELOG.md')
            $copied = 0
            Get-ChildItem -Path $repoCache -Recurse -Filter '*.md' -File | ForEach-Object {
                $relPath = $_.FullName.Substring($repoCache.Length).TrimStart('\','/')
                $top     = ($relPath -split '[\\/]')[0]
                # skip docs at top level only
                if ($skipNames -contains $top) { return }
                # skip files inside .git or examples or scripts
                if ($relPath -match '^(\.git|examples|scripts|integrations)([\\/]|$)') { return }

                $dest = Join-Path $AgentsDir $relPath
                $destDir = Split-Path $dest -Parent
                Invoke-Action {
                    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
                    if ((Test-Path $dest) -and -not $Force) {
                        # overwrite by default for sync behavior, unless we add a -NoOverwrite later
                        Copy-Item $_.FullName $dest -Force
                    } else {
                        Copy-Item $_.FullName $dest -Force
                    }
                } "copy $relPath -> agents/"
                $copied++
            }
            Write-Ok "installed $copied agent file(s) to $AgentsDir"
            $installed += "$($src.Name) ($copied agents)"
        }

        'skills' {
            # Each top-level dir in the source repo is treated as a skill.
            # Copy each as ~/.claude/skills/<name>/
            $copied = 0
            Get-ChildItem -Path $repoCache -Directory | Where-Object { $_.Name -ne '.git' -and $_.Name -ne '.github' } | ForEach-Object {
                $dest = Join-Path $SkillsDir $_.Name
                Invoke-Action {
                    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
                    Copy-Item $_.FullName $dest -Recurse -Force
                } "copy skill $($_.Name) -> skills/"
                $copied++
            }
            Write-Ok "installed $copied skill(s) to $SkillsDir"
            $installed += "$($src.Name) ($copied skills)"
        }

        'gstack' {
            # gstack manages its own install. Place it under ~/.claude/skills/gstack
            # and run its setup script via bash if available.
            $gstackDest = Join-Path $SkillsDir 'gstack'
            Invoke-Action {
                if (Test-Path $gstackDest) { Remove-Item $gstackDest -Recurse -Force }
                Copy-Item $repoCache $gstackDest -Recurse -Force
            } "copy gstack -> $gstackDest"

            $setupScript = Join-Path $gstackDest 'setup'
            if (Test-Path $setupScript) {
                if ($bashPath) {
                    Write-Ok "running gstack setup via $bashPath"
                    Invoke-Action {
                        Push-Location $gstackDest
                        & $bashPath './setup' 2>&1 | Tee-Object -FilePath $LogFile -Append
                        Pop-Location
                    } "bash setup (gstack)"
                } else {
                    Write-Warn "skipping gstack ./setup - no bash available."
                    Write-Warn "After installing Git Bash, run: bash $setupScript"
                }
            } else {
                Write-Warn "gstack repo has no ./setup script - skipping that step"
            }
            $installed += 'gstack'
        }

        default {
            Write-Warn "unknown source type '$($src.Type)' for $($src.Name) - skipping"
            $skipped += $src.Name
        }
    }
    Write-Host ""
}

# ---- summary ----
Write-Step "Summary"
if ($installed.Count -gt 0) {
    Write-Host "Installed:" -ForegroundColor Green
    $installed | ForEach-Object { Write-Host "  - $_" }
}
if ($skipped.Count -gt 0) {
    Write-Host "Skipped:" -ForegroundColor Yellow
    $skipped | ForEach-Object { Write-Host "  - $_" }
}

Write-Host ""
Write-Host "Agents installed under: $AgentsDir"
Write-Host "Skills installed under: $SkillsDir"
Write-Host "Cache (safe to delete): $CacheDir"
Write-Host ""
Write-Host "Open Claude Code in any project and the agents will be available globally." -ForegroundColor Cyan

if (-not $bashPath) {
    Write-Host ""
    Write-Warn "Reminder: Claude Code itself requires Git Bash on Windows."
    Write-Warn "Install from https://git-scm.com/download/win then run gstack setup manually:"
    Write-Warn "    bash $SkillsDir\gstack\setup"
}
