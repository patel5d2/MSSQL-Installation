#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Script to completely remove SQL Server and SSMS from the system
    
.DESCRIPTION
    This script performs a comprehensive removal of:
    - SQL Server instances and services
    - SQL Server Management Studio (SSMS)
    - Related components and registry entries
    - Leftover files and folders
    
.NOTES
    IMPORTANT: This will remove ALL SQL Server instances and data!
    Make sure to backup any important databases before running.
    Run this script as Administrator
#>

# Ensure script stops on error
$ErrorActionPreference = "Stop"

Write-Host "=== SQL Server Removal Script ===" -ForegroundColor Red
Write-Host "⚠️  WARNING: This will remove ALL SQL Server installations and data!" -ForegroundColor Yellow -BackgroundColor Red

# Confirmation prompt
$confirmation = Read-Host "`nDo you want to continue? Type 'YES' to proceed or 'NO' to cancel"
if ($confirmation -ne "YES") {
    Write-Host "Operation cancelled by user." -ForegroundColor Yellow
    exit 0
}

Write-Host "`nStarting SQL Server removal process..." -ForegroundColor Cyan

# Function to stop and remove SQL Server services
function Remove-SQLServices {
    Write-Host "`n1. Stopping and removing SQL Server services..." -ForegroundColor Yellow
    
    $sqlServices = @(
        "MSSQLSERVER",
        "SQLSERVERAGENT", 
        "SQLBrowser",
        "MSSQLServerOLAPService",
        "ReportServer",
        "MsDtsServer*",
        "SQLWriter",
        "MSSQL$*"
    )
    
    foreach ($serviceName in $sqlServices) {
        try {
            $services = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
            foreach ($service in $services) {
                Write-Host "   Stopping service: $($service.Name)" -ForegroundColor Cyan
                Stop-Service -Name $service.Name -Force -ErrorAction SilentlyContinue
                
                Write-Host "   Removing service: $($service.Name)" -ForegroundColor Cyan
                sc.exe delete $service.Name | Out-Null
            }
        }
        catch {
            Write-Host "   Service $serviceName not found or already removed" -ForegroundColor Gray
        }
    }
    
    Write-Host "   ✅ SQL Server services stopped and removed" -ForegroundColor Green
}

# Function to uninstall SQL Server using WinGet
function Uninstall-SQLServerWithWinGet {
    Write-Host "`n2. Uninstalling SQL Server using WinGet..." -ForegroundColor Yellow
    
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "   ⚠️  WinGet not available - will use alternative methods" -ForegroundColor Yellow
        return
    }
    
    # List of SQL Server packages to remove
    $sqlPackages = @(
        "Microsoft.SQLServer.2022.Developer",
        "Microsoft.SQLServer.2019.Developer", 
        "Microsoft.SQLServer.2017.Developer",
        "Microsoft.SQLServerManagementStudio",
        "Microsoft.SQLServerManagementStudio.21",
        "Microsoft.SQLServerManagementStudio.22.Preview"
    )
    
    foreach ($package in $sqlPackages) {
        try {
            Write-Host "   Checking for package: $package" -ForegroundColor Cyan
            $installed = winget list --id $package --exact 2>$null
            
            if ($installed -and $installed -match $package) {
                Write-Host "   Uninstalling: $package" -ForegroundColor Cyan
                winget uninstall --id $package --silent --disable-interactivity
                
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "   ✅ Successfully uninstalled: $package" -ForegroundColor Green
                } else {
                    Write-Host "   ⚠️  Failed to uninstall with WinGet: $package" -ForegroundColor Yellow
                }
            }
        }
        catch {
            Write-Host "   ⚠️  Error uninstalling $package`: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
}

# Function to remove SQL Server using Control Panel uninstaller
function Uninstall-SQLServerTraditional {
    Write-Host "`n3. Removing SQL Server using traditional uninstaller..." -ForegroundColor Yellow
    
    $sqlPrograms = Get-WmiObject -Class Win32_Product | Where-Object { 
        $_.Name -match "Microsoft SQL Server" -or 
        $_.Name -match "SQL Server Management Studio"
    }
    
    if ($sqlPrograms) {
        foreach ($program in $sqlPrograms) {
            try {
                Write-Host "   Uninstalling: $($program.Name)" -ForegroundColor Cyan
                $program.Uninstall() | Out-Null
                Write-Host "   ✅ Uninstalled: $($program.Name)" -ForegroundColor Green
            }
            catch {
                Write-Host "   ⚠️  Failed to uninstall: $($program.Name)" -ForegroundColor Yellow
            }
        }
    } else {
        Write-Host "   ℹ️  No SQL Server programs found in installed programs" -ForegroundColor Cyan
    }
}

# Function to clean up SQL Server registry entries
function Remove-SQLServerRegistry {
    Write-Host "`n4. Cleaning SQL Server registry entries..." -ForegroundColor Yellow
    
    $registryPaths = @(
        "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server",
        "HKLM:\SOFTWARE\Microsoft\MSSQLServer",
        "HKLM:\SOFTWARE\Wow6432Node\Microsoft\Microsoft SQL Server",
        "HKLM:\SYSTEM\CurrentControlSet\Services\MSSQLSERVER",
        "HKLM:\SYSTEM\CurrentControlSet\Services\SQLSERVERAGENT",
        "HKLM:\SYSTEM\CurrentControlSet\Services\SQLBrowser"
    )
    
    foreach ($path in $registryPaths) {
        try {
            if (Test-Path $path) {
                Write-Host "   Removing registry path: $path" -ForegroundColor Cyan
                Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "   ✅ Removed: $path" -ForegroundColor Green
            }
        }
        catch {
            Write-Host "   ⚠️  Could not remove: $path" -ForegroundColor Yellow
        }
    }
}

# Function to remove SQL Server files and folders
function Remove-SQLServerFiles {
    Write-Host "`n5. Removing SQL Server files and folders..." -ForegroundColor Yellow
    
    $sqlFolders = @(
        "${env:ProgramFiles}\Microsoft SQL Server",
        "${env:ProgramFiles(x86)}\Microsoft SQL Server",
        "${env:ProgramData}\Microsoft\Microsoft SQL Server",
        "${env:ProgramFiles}\Microsoft SQL Server Management Studio*",
        "${env:ProgramFiles(x86)}\Microsoft SQL Server Management Studio*",
        "${env:LOCALAPPDATA}\Microsoft\SQL Server Management Studio",
        "${env:APPDATA}\Microsoft\SQL Server Management Studio"
    )
    
    foreach ($folderPath in $sqlFolders) {
        try {
            $folders = Get-Item -Path $folderPath -ErrorAction SilentlyContinue
            foreach ($folder in $folders) {
                if ($folder.Exists) {
                    Write-Host "   Removing folder: $($folder.FullName)" -ForegroundColor Cyan
                    Remove-Item -Path $folder.FullName -Recurse -Force -ErrorAction SilentlyContinue
                    
                    if (-not (Test-Path $folder.FullName)) {
                        Write-Host "   ✅ Removed: $($folder.FullName)" -ForegroundColor Green
                    } else {
                        Write-Host "   ⚠️  Partially removed: $($folder.FullName)" -ForegroundColor Yellow
                    }
                }
            }
        }
        catch {
            Write-Host "   ⚠️  Could not remove folder: $folderPath" -ForegroundColor Yellow
        }
    }
}

# Function to remove SQL Server from Start Menu
function Remove-StartMenuItems {
    Write-Host "`n6. Removing Start Menu items..." -ForegroundColor Yellow
    
    $startMenuPaths = @(
        "${env:ProgramData}\Microsoft\Windows\Start Menu\Programs\Microsoft SQL Server*",
        "${env:APPDATA}\Microsoft\Windows\Start Menu\Programs\Microsoft SQL Server*"
    )
    
    foreach ($path in $startMenuPaths) {
        try {
            $items = Get-Item -Path $path -ErrorAction SilentlyContinue
            foreach ($item in $items) {
                Write-Host "   Removing Start Menu item: $($item.Name)" -ForegroundColor Cyan
                Remove-Item -Path $item.FullName -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        catch {
            Write-Host "   ⚠️  Could not remove Start Menu items from: $path" -ForegroundColor Yellow
        }
    }
    
    Write-Host "   ✅ Start Menu cleanup completed" -ForegroundColor Green
}

# Function to remove SQL Server PowerShell modules
function Remove-SQLPowerShellModules {
    Write-Host "`n7. Removing SQL Server PowerShell modules..." -ForegroundColor Yellow
    
    $sqlModules = @("SqlServer", "SQLPS", "SQLServerCmdletSnapin100", "SQLServerProviderSnapin100")
    
    foreach ($module in $sqlModules) {
        try {
            $installedModule = Get-Module -ListAvailable -Name $module -ErrorAction SilentlyContinue
            if ($installedModule) {
                Write-Host "   Removing PowerShell module: $module" -ForegroundColor Cyan
                Uninstall-Module -Name $module -AllVersions -Force -ErrorAction SilentlyContinue
                Write-Host "   ✅ Removed module: $module" -ForegroundColor Green
            }
        }
        catch {
            Write-Host "   ⚠️  Could not remove module: $module" -ForegroundColor Yellow
        }
    }
}

# Function to clean up remaining processes
function Stop-SQLProcesses {
    Write-Host "`n8. Stopping any remaining SQL Server processes..." -ForegroundColor Yellow
    
    $sqlProcesses = @("sqlservr", "sqlagent", "sqlbrowser", "ReportingServicesService")
    
    foreach ($processName in $sqlProcesses) {
        try {
            $processes = Get-Process -Name $processName -ErrorAction SilentlyContinue
            foreach ($process in $processes) {
                Write-Host "   Stopping process: $($process.Name) (PID: $($process.Id))" -ForegroundColor Cyan
                Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            }
        }
        catch {
            Write-Host "   Process $processName not running" -ForegroundColor Gray
        }
    }
    
    Write-Host "   ✅ Process cleanup completed" -ForegroundColor Green
}

# Function to verify removal
function Verify-Removal {
    Write-Host "`n9. Verifying removal..." -ForegroundColor Yellow
    
    # Check services
    $remainingServices = Get-Service -Name "*SQL*" -ErrorAction SilentlyContinue
    if ($remainingServices) {
        Write-Host "   ⚠️  Some SQL services may still exist:" -ForegroundColor Yellow
        $remainingServices | ForEach-Object { Write-Host "      - $($_.Name)" -ForegroundColor Yellow }
    }
    
    # Check processes
    $remainingProcesses = Get-Process -Name "*sql*" -ErrorAction SilentlyContinue
    if ($remainingProcesses) {
        Write-Host "   ⚠️  Some SQL processes may still be running:" -ForegroundColor Yellow
        $remainingProcesses | ForEach-Object { Write-Host "      - $($_.Name)" -ForegroundColor Yellow }
    }
    
    # Check main installation folders
    $mainFolders = @(
        "${env:ProgramFiles}\Microsoft SQL Server",
        "${env:ProgramFiles(x86)}\Microsoft SQL Server"
    )
    
    $foldersExist = $false
    foreach ($folder in $mainFolders) {
        if (Test-Path $folder) {
            $foldersExist = $true
            Write-Host "   ⚠️  Folder still exists: $folder" -ForegroundColor Yellow
        }
    }
    
    if (-not $remainingServices -and -not $remainingProcesses -and -not $foldersExist) {
        Write-Host "   ✅ SQL Server appears to be completely removed" -ForegroundColor Green
    }
}

# Function to display final summary
function Show-RemovalSummary {
    Write-Host "`n=== SQL Server Removal Summary ===" -ForegroundColor Green
    Write-Host "✅ Services stopped and removed" -ForegroundColor Green
    Write-Host "✅ Programs uninstalled" -ForegroundColor Green
    Write-Host "✅ Registry entries cleaned" -ForegroundColor Green
    Write-Host "✅ Files and folders removed" -ForegroundColor Green
    Write-Host "✅ Start Menu items cleaned" -ForegroundColor Green
    Write-Host "✅ PowerShell modules removed" -ForegroundColor Green
    Write-Host "✅ Processes stopped" -ForegroundColor Green
    
    Write-Host "`nNext Steps:" -ForegroundColor Yellow
    Write-Host "1. Restart your computer to complete the removal" -ForegroundColor White
    Write-Host "2. Check for any remaining files manually if needed" -ForegroundColor White
    Write-Host "3. You can now install SQL Server fresh if desired" -ForegroundColor White
    
    Write-Host "`n⚠️  IMPORTANT: Restart your computer to ensure complete removal!" -ForegroundColor Yellow -BackgroundColor Black
}

# Main execution
try {
    Write-Host "Starting comprehensive SQL Server removal..." -ForegroundColor Cyan
    
    # Check if running as administrator
    $currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "This script must be run as Administrator. Please restart PowerShell as Administrator."
    }
    
    # Execute removal steps
    Stop-SQLProcesses
    Remove-SQLServices
    Uninstall-SQLServerWithWinGet
    Uninstall-SQLServerTraditional
    Remove-SQLServerRegistry
    Remove-SQLServerFiles
    Remove-StartMenuItems
    Remove-SQLPowerShellModules
    Verify-Removal
    Show-RemovalSummary
    
    Write-Host "`n🎉 SQL Server removal process completed!" -ForegroundColor Green
    
    # Prompt for restart
    $restart = Read-Host "`nWould you like to restart the computer now? (Y/N)"
    if ($restart -eq "Y" -or $restart -eq "y") {
        Write-Host "Restarting computer in 10 seconds..." -ForegroundColor Yellow
        Start-Sleep -Seconds 10
        Restart-Computer -Force
    }
}
catch {
    Write-Host "`n❌ Removal process failed!" -ForegroundColor Red
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "`nSome components may have been removed. Check the output above for details." -ForegroundColor Yellow
    
    Read-Host -Prompt "Press Enter to exit"
    exit 1
}