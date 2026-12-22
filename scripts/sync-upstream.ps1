<#
.SYNOPSIS
    Sync upstream A7s-AI/a7s-builder@main into local/origin main, and optionally merge into custom.
.EXAMPLE
    .\scripts\sync-upstream.ps1
    Only fetches upstream, fast-forwards main, pushes origin/main, and reports pending commits for custom.
.EXAMPLE
    .\scripts\sync-upstream.ps1 -MergeToCustom
    Syncs main and merges main into custom locally (does not push custom automatically).
.EXAMPLE
    .\scripts\sync-upstream.ps1 -MergeToCustom -PushCustom
    Syncs main, merges main into custom, and pushes origin/custom if merge succeeds cleanly.
#>
[CmdletBinding()]
param(
    [switch]$MergeToCustom,
    [switch]$PushCustom,
    [switch]$PushTags
)

$ErrorActionPreference = "Stop"

function Invoke-Git {
    param([Parameter(Mandatory)][string[]]$Args)
    & git @Args
    if ($LASTEXITCODE -ne 0) {
        throw "git $($Args -join ' ') failed with exit code $LASTEXITCODE"
    }
}

$repoRoot = (git rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $repoRoot) {
    throw "Not inside a git repository."
}

Push-Location $repoRoot
try {
    # 1. Require clean working tree so we never lose uncommitted work
    $status = git status --porcelain
    if ($status) {
        Write-Error "Working tree is not clean. Commit or stash your changes before syncing."
        exit 1
    }

    $originalBranch = (git rev-parse --abbrev-ref HEAD).Trim()

    # 2. Ensure upstream remote exists and stays read-only
    $remotes = git remote
    if ($remotes -notcontains "upstream") {
        Invoke-Git @("remote", "add", "upstream", "https://github.com/A7s-AI/a7s-builder.git")
    }
    Invoke-Git @("remote", "set-url", "--push", "upstream", "DISABLED")

    # 3. Fetch upstream (with tags locally for diff/reference) and origin
    Write-Host "[1/4] Fetching upstream and origin..." -ForegroundColor Cyan
    Invoke-Git @("fetch", "upstream", "--tags")
    Invoke-Git @("fetch", "origin")

    # 4. Fast-forward main strictly to upstream/main
    Write-Host "[2/4] Updating main (strict fast-forward from upstream/main)..." -ForegroundColor Cyan
    Invoke-Git @("checkout", "main")
    $beforeSha = (git rev-parse --short HEAD).Trim()
    Invoke-Git @("merge", "--ff-only", "upstream/main")
    $afterSha = (git rev-parse --short HEAD).Trim()

    if ($beforeSha -ne $afterSha) {
        Write-Host "  main advanced: $beforeSha -> $afterSha" -ForegroundColor Green
        Invoke-Git @("log", "--oneline", "$beforeSha..$afterSha")
    } else {
        Write-Host "  main is already up to date ($afterSha)." -ForegroundColor DarkGray
    }

    # Push main to origin (skip v* tags by default to avoid triggering upstream release.yml on fork)
    Write-Host "[3/4] Pushing origin/main..." -ForegroundColor Cyan
    if ($PushTags) {
        Invoke-Git @("push", "origin", "main", "--tags")
    } else {
        Invoke-Git @("push", "origin", "main")
    }

    # 5. Report pending commits on main not yet in custom
    $pendingCount = [int](git rev-list --count custom..main).Trim()
    Write-Host "[4/4] Pending upstream commits not yet merged into custom: $pendingCount" -ForegroundColor Cyan
    if ($pendingCount -gt 0) {
        git log --oneline -n 20 custom..main
    }

    # 6. Optional merge into custom
    if ($MergeToCustom) {
        Invoke-Git @("checkout", "custom")
        if ($pendingCount -eq 0) {
            Write-Host "custom already includes all commits from main." -ForegroundColor Green
        } else {
            Write-Host "Merging main into custom..." -ForegroundColor Cyan
            & git merge main --no-edit
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Merge conflicts detected in custom. Resolve them, run 'git commit', then 'git push origin custom'."
                git status --short
                exit 2
            }
            Write-Host "Merged main into custom cleanly." -ForegroundColor Green
            if ($PushCustom) {
                Invoke-Git @("push", "origin", "custom")
                Write-Host "Pushed origin/custom." -ForegroundColor Green
            }
        }
    } else {
        # Return to original branch
        if ($originalBranch -and $originalBranch -ne "HEAD" -and $originalBranch -ne "main") {
            Invoke-Git @("checkout", $originalBranch)
        }
    }
} finally {
    Pop-Location
}
