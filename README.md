
# Neo Process Manager

A PowerShell-based Windows automation tool designed to detect and manage selected running applications before assessment sessions.

The tool identifies restricted processes using exact process-name matching, helps prevent accidental termination of unrelated applications, and provides a preview mode before performing cleanup.

## Features

- **Process Detection:** Identifies selected browsers, communication apps, coding tools, and screen-capture applications.
- **Exact Name Matching:** Reduces false positives by avoiding broad wildcard matching.
- **Duplicate Prevention:** Uses a HashSet to maintain unique process names.
- **Single Process Scan:** Retrieves running processes once to reduce repeated system queries.
- **Process Verification:** Checks process identity and start time before termination.
- **WhatIf Support:** Preview which processes would be terminated without actually closing them.
- **Error Handling:** Handles process termination failures and displays error messages.
- **Execution Summary:** Displays detected, closed, skipped, and failed process counts.

## Technologies Used

- PowerShell
- Windows Process Management
- .NET Collections (HashSet)
- Git & GitHub

## Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1 or later
- Permission to manage the selected processes

## Installation

Clone the repository:

```bash
git clone https://github.com/hamlesh17-ux/neo-process-manager.git
```

Navigate to the project directory:

```bash
cd neo-process-manager
```

## Usage

### 1. Preview Mode

Preview the processes that would be terminated without actually closing them.

```powershell
.\neo-process manager.ps1 -WhatIf
```

### 2. Execute Process Cleanup

Run the script normally:

```powershell
.\neo-process manager.ps1
```

### 3. Confirmation Mode

Request confirmation before each process termination:

```powershell
.\neo-process manager.ps1 -Confirm
```

## How It Works

1. Initializes a list of restricted process names.
2. Retrieves the currently running Windows processes.
3. Compares running processes against the restricted list.
4. Identifies matching processes while protecting the script's own process.
5. Verifies process identity before termination.
6. Terminates matching processes when approved.
7. Displays an execution summary.

## Disclaimer

This project is intended for legitimate Windows process management and assessment preparation.

It does not bypass assessment security mechanisms or guarantee compliance with any institution's examination policies. Always follow your institution's rules.






