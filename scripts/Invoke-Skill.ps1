<#
.SYNOPSIS
PowerShell runner for standalone skill repository mob-offline-first-local-sync.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/mob-offline-first-local-sync'
)

$ErrorActionPreference = 'Stop'
$SkillId = '080'
$SkillSlug = 'mob-offline-first-local-sync'
$RepoUrl = 'https://github.com/vbc-official/mob-offline-first-local-sync.git'

$RequiredInputs = @(
    @{ Field = 'Local Storage Engine'; Detail = 'Room (Android), SwiftData/CoreData/GRDB (iOS), SQLite/Drift (Flutter), or WatermelonDB/OP-SQLite (RN).' },
    @{ Field = 'Sync Protocol'; Detail = 'Delta pull cursor/watermark API, batch push endpoint, and conflict policy.' },
    @{ Field = 'Data Volume & Retention'; Detail = 'Expected record counts, attachment caching, and local eviction rules.' },
    @{ Field = 'Background Constraints'; Detail = 'Network type requirements (Wi-Fi vs cellular), battery rules, and sync frequency.' }
)
$Checklist = @(
    'Local DB schema with sync metadata and atomic outbox_mutations table.',
    'Idempotent push/pull sync engine with exponential backoff and conflict handling.',
    'OS-native background task registration (WorkManager / BGTaskScheduler).',
    'Automated tests covering offline writes, mid-sync termination, and 409 conflict resolution.'
)

$WorkflowSteps = @(
    @{ Step = 'Design Local Schema and Sync Metadata'; Actions = @('Add id (UUIDv4), updated_at, sync_status (synced, pending, failed), and version/etag columns to entities.', 'Create a persistent outbox_mutations table storing operation type, payload JSON, idempotency key, and retry count.') },
    @{ Step = 'Implement Optimistic Local Writes'; Actions = @('Write entity changes and outbox entries inside a single atomic SQLite transaction.', 'Emit reactive DB query streams to the UI immediately so offline edits feel instantaneous.') },
    @{ Step = 'Build Idempotent Push and Delta Pull Engine'; Actions = @('Flush pending outbox mutations in FIFO order with exponential backoff + jitter on transient 5xx/network errors.', 'Pull server changes using a monotonic cursor (last_synced_at or sequence_id) and upsert within a transaction.') },
    @{ Step = 'Implement Conflict Detection and Resolution'; Actions = @('Send base version/ETag on updates so the server can detect stale writes and return 409 Conflict.', 'Apply the chosen policy (Last-Write-Wins, server-wins, or user merge prompt) and mark resolved state.') },
    @{ Step = 'Schedule OS Background Sync Tasks'; Actions = @('Use WorkManager (Connected network constraint) on Android and BGAppRefreshTask/BGProcessingTask on iOS.', 'Test airplane-mode toggles, mid-sync app kills, and 409 conflict scenarios.') }
)
$Rules = @(
    'Retry backoff formula: delay = min(maxDelay, baseDelay * 2^attempt) + randomJitter(0..1000ms).',
    'Never delete an outbox item until the server returns 2xx or a non-retryable 4xx error is explicitly handled.',
    'Always run pull-merge and outbox-cleanup inside database transactions to prevent partial state.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Offline-First Mobile Data Storage and Conflict-Safe Background Sync'
            Category = 'Mobile, Desktop & Extensions'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
