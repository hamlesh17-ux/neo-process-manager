[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param()

Write-Host "Scanning for restricted apps, browsers, and background tools..." -ForegroundColor Cyan

# Match exact executable process names (without .exe). Avoid broad wildcards such as
# '*screen*' and '*obs*', which can match unrelated Windows processes.
$restrictedProcessNames = [System.Collections.Generic.HashSet[string]]::new(
    [System.StringComparer]::OrdinalIgnoreCase
)

@(
    # Browsers
    'brave', 'chrome', 'firefox', 'msedge', 'opera', 'vivaldi', 'arc',
    'waterfox', 'librewolf', 'yandex', 'comet', 'zen', 'tor',
    'duckduckgo', 'floorp', 'iexplore',

    # Communication and meetings
    'whatsapp', 'discord', 'slack', 'telegram', 'skype', 'zoom',
    'teams', 'ms-teams', 'webex', 'signal', 'viber', 'element',

    # AI, coding, and notes
    'copilot', 'copilotapp', 'copilotapphost', 'chatgpt', 'antigravity', 'language_server', 'claude',
    'perplexity', 'cursor', 'windsurf', 'code', 'code - insiders',
    'ollama', 'lmstudio', 'grammarly', 'notion', 'obsidian',

    # Capture, remote access, and screen sharing
    'obs64', 'obs32', 'teamviewer', 'anydesk', 'sharex', 'greenshot',
    'lightshot', 'flameshot', 'streamlabs', 'loom', 'rustdesk',
    'parsec', 'splashtop', 'vnc', 'mstsc', 'quickassist',
    'snippingtool',

    # Editors and notes
    'notepad', 'notepad++', 'sublime_text', 'onenote', 'stickynotes'
) | ForEach-Object { [void]$restrictedProcessNames.Add($_) }

$detectedCount = 0
$closedCount = 0
$skippedCount = 0
$failedCount = 0

# Query the process table once rather than once per restricted name.
try {
    $runningProcesses = @(Get-Process -ErrorAction Stop)
} catch {
    Write-Error "Could not enumerate running processes: $($_.Exception.Message)"
    exit 1
}

foreach ($proc in $runningProcesses) {
    if ($proc.Id -eq $PID -or -not $restrictedProcessNames.Contains($proc.ProcessName)) {
        continue
    }

    $detectedCount++
    $processLabel = '{0} (PID {1})' -f $proc.ProcessName, $proc.Id
    Write-Host "Detected: $processLabel" -ForegroundColor Yellow

    if (-not $PSCmdlet.ShouldProcess($processLabel, 'Terminate restricted process')) {
        $skippedCount++
        continue
    }

    try {
        # Re-check the process before stopping it. Comparing start time helps avoid
        # accidentally acting on a different process if Windows has reused the PID.
        $currentProcess = Get-Process -Id $proc.Id -ErrorAction Stop
        if ($currentProcess.ProcessName -ne $proc.ProcessName) {
            throw "The process identity changed after detection."
        }

        $originalStartTime = $proc.StartTime
        $currentStartTime = $currentProcess.StartTime
        if ($originalStartTime -ne $currentStartTime) {
            throw "The process instance changed after detection."
        }

        Stop-Process -InputObject $currentProcess -Force -ErrorAction Stop
        $closedCount++
        Write-Host "  Closed: $processLabel" -ForegroundColor Green
    } catch [System.ArgumentException] {
        # The process may have exited between enumeration and termination.
        $skippedCount++
        Write-Host "  Skipped: process already exited or is no longer available." -ForegroundColor DarkYellow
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
