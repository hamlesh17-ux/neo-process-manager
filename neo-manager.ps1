[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param()

Write-Host "Scanning for restricted apps, browsers, and background tools..." -ForegroundColor Cyan

# Exact process names (without .exe) plus targeted prefixes to avoid false positives
# on unrelated Windows processes (unlike broad wildcards such as '*screen*' or '*obs*').
$restrictedProcessNames = [System.Collections.Generic.HashSet[string]]::new(
    [System.StringComparer]::OrdinalIgnoreCase
)

@(
    # Browsers
    'brave', 'chrome', 'firefox', 'msedge', 'opera', 'opera_gx', 'vivaldi', 'arc',
    'waterfox', 'librewolf', 'yandex', 'comet', 'zen', 'tor',
    'duckduckgo', 'floorp', 'iexplore',

    # Communication and meetings
    'whatsapp', 'whatsapp.root', 'discord', 'slack', 'telegram', 'skype', 'zoom',
    'cpthost', 'teams', 'ms-teams', 'webex', 'signal', 'viber', 'element',

    # AI, coding, and notes
    'copilot', 'copilotapp', 'copilotapphost', 'chatgpt', 'antigravity', 'claude',
    'perplexity', 'cursor', 'windsurf', 'code', 'code - insiders',
    'ollama', 'lmstudio', 'lm studio', 'grammarly', 'notion', 'obsidian',

    # Capture, remote access, and screen sharing
    'obs', 'obs64', 'obs32', 'teamviewer', 'anydesk', 'sharex', 'greenshot',
    'lightshot', 'flameshot', 'loom', 'rustdesk', 'parsec',
    'vncviewer', 'vncserver', 'tvnviewer', 'tvnserver',
    'mstsc', 'quickassist', 'snippingtool',

    # Editors and notes
    'notepad', 'notepad++', 'sublime_text', 'onenote', 'onenotem',
    'stickynotes', 'microsoft.notes', 'stikynot'
) | ForEach-Object { [void]$restrictedProcessNames.Add($_) }

$restrictedProcessPatterns = @(
    'language_server*',
    'splashtop*',
    'streamlabs*',
    'winvnc*'
)

function Test-RestrictedProcessName {
    param([Parameter(Mandatory)][string]$Name)

    if ($restrictedProcessNames.Contains($Name)) {
        return $true
    }

    foreach ($pattern in $restrictedProcessPatterns) {
        if ($Name -like $pattern) {
            return $true
        }
    }

    return $false
}

function Get-SafeStartTime {
    param([Parameter(Mandatory)][System.Diagnostics.Process]$Process)

    try {
        return $Process.StartTime
    } catch {
        return $null
    }
}

function Get-AncestorProcessIds {
    param([Parameter(Mandatory)][int]$ProcessId)

    $ancestors = [System.Collections.Generic.HashSet[int]]::new()
    # Prevent -WhatIf from leaking into CimCmdlets module import (Set-Alias) inside this helper.
    $WhatIfPreference = $false
    try {
        $parentMap = @{}
        foreach ($item in (Get-CimInstance -ClassName Win32_Process -Property ProcessId, ParentProcessId -ErrorAction Stop)) {
            $parentMap[[int]$item.ProcessId] = [int]$item.ParentProcessId
        }

        $current = $ProcessId
        while ($parentMap.ContainsKey($current)) {
            $parentId = $parentMap[$current]
            if ($parentId -le 0 -or $parentId -eq $current -or -not $ancestors.Add($parentId)) {
                break
            }
            $current = $parentId
        }
    } catch {
        # Non-fatal: fall back to default termination order if WMI/CIM is unavailable.
    }

    return $ancestors
}

$detectedCount = 0
$closedCount = 0
$skippedCount = 0
$failedCount = 0

try {
    $runningProcesses = @(Get-Process -ErrorAction Stop)
} catch {
    Write-Error "Could not enumerate running processes: $($_.Exception.Message)"
    if (-not $WhatIfPreference) {
        Start-Sleep -Seconds 3
    }
    exit 1
}

$ancestorIds = Get-AncestorProcessIds -ProcessId $PID

$matchedProcesses = @(
    $runningProcesses |
        Where-Object { $_.Id -ne $PID -and (Test-RestrictedProcessName -Name $_.ProcessName) } |
        Sort-Object @{ Expression = { $ancestorIds.Contains($_.Id) } }, ProcessName, Id
)

foreach ($proc in $matchedProcesses) {
    $detectedCount++
    $isAncestor = $ancestorIds.Contains($proc.Id)
    $processLabel = '{0} (PID {1})' -f $proc.ProcessName, $proc.Id

    if ($isAncestor) {
        Write-Host "Detected host/ancestor process (closing last): $processLabel" -ForegroundColor Yellow
    } else {
        Write-Host "Detected: $processLabel" -ForegroundColor Yellow
    }

    if (-not $PSCmdlet.ShouldProcess($processLabel, 'Terminate restricted process')) {
        $skippedCount++
        continue
    }

    try {
        # Re-check the process before stopping it to guard against PID reuse.
        $currentProcess = Get-Process -Id $proc.Id -ErrorAction Stop
        if ($currentProcess.ProcessName -ne $proc.ProcessName) {
            throw "The process identity changed after detection."
        }

        $originalStartTime = Get-SafeStartTime -Process $proc
        $currentStartTime = Get-SafeStartTime -Process $currentProcess
        if ($null -ne $originalStartTime -and $null -ne $currentStartTime -and $originalStartTime -ne $currentStartTime) {
            throw "The process instance changed after detection."
        }

        Stop-Process -InputObject $currentProcess -Force -ErrorAction Stop
        $closedCount++
        Write-Host "  Closed: $processLabel" -ForegroundColor Green
    } catch [Microsoft.PowerShell.Commands.ProcessCommandException], [System.InvalidOperationException], [System.ArgumentException] {
        # Already exited (for example, child processes closed when their parent was terminated).
        $skippedCount++
        Write-Host "  Skipped: process already exited." -ForegroundColor DarkYellow
    } catch [System.ComponentModel.Win32Exception] {
        $failedCount++
        Write-Host "  Failed to close ${processLabel}: Access denied (try running as Administrator)." -ForegroundColor Red
    } catch {
        $failedCount++
        Write-Host "  Failed to close ${processLabel}: $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "`nCleanup summary" -ForegroundColor Cyan
Write-Host "  Detected: $detectedCount"
Write-Host "  Closed:   $closedCount" -ForegroundColor Green
Write-Host "  Skipped:  $skippedCount" -ForegroundColor DarkYellow
Write-Host "  Failed:   $failedCount" -ForegroundColor Red
Write-Host "`nCleanup complete. Launch NeoBrowser from your Desktop or Start Menu." -ForegroundColor White

if (-not $WhatIfPreference) {
    Start-Sleep -Seconds 3
}