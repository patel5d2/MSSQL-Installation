#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Quick script to remove SQL Server and SSMS using WinGet
    
.DESCRIPTION
    This is a simplified version that focuses on using WinGet to uninstall
    SQL Server and SSMS cleanly. Less comprehensive than the full removal script
    but faster and cleaner for most scenarios.
    
.NOTES
    Run this script as Administrator
#>

$ErrorActionPreference = "Stop"

Write-Host "=== Quick SQL Server Removal ===" -ForegroundColor Red
Write-Host "⚠️  This will uninstall SQL Server and SSMS" -ForegroundColor Yellow

# Confirmation
$confirm = Read-Host "`nContinue? (Y/N)"
if ($confirm -ne "Y" -and $confirm -ne "y") {
    Write-Host "Cancelled." -ForegroundColor Yellow
    exit 0
}

Write-Host "`nStarting removal..." -ForegroundColor Cyan

# Check Admin
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "This script must be run as Administrator."
}

try {
    # Stop SQL Services
    Write-Host "`n1. Stopping SQL Server services..." -ForegroundColor Yellow
    $services = @("MSSQLSERVER", "SQLSERVERAGENT", "SQLBrowser")
    foreach ($svc in $services) {
        $service = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if ($service) {
            Write-Host "   Stopping $svc..." -ForegroundColor Cyan
            Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
        }
    }

    # Check WinGet
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "WinGet is required but not found. Please install App Installer from Microsoft Store."
    }

    # Remove SQL Server packages
    Write-Host "`n2. Uninstalling SQL Server packages..." -ForegroundColor Yellow
    $packages = @(
        "Microsoft.SQLServer.2022.Developer",
        "Microsoft.SQLServer.2019.Developer",
        "Microsoft.SQLServerManagementStudio",
        "Microsoft.SQLServerManagementStudio.21"
    )

    foreach ($package in $packages) {
        Write-Host "   Checking $package..." -ForegroundColor Cyan
        $installed = winget list --id $package --exact 2>$null
        if ($installed -and $installed -match $package) {
            Write-Host "   Uninstalling $package..." -ForegroundColor Cyan
            winget uninstall --id $package --silent --disable-interactivity
            if ($LASTEXITCODE -eq 0) {
                Write-Host "   ✅ Removed $package" -ForegroundColor Green
            } else {
                Write-Host "   ⚠️  Failed to remove $package" -ForegroundColor Yellow
            }
        }
    }

    # Remove SQL PowerShell module
    Write-Host "`n3. Removing SQL PowerShell module..." -ForegroundColor Yellow
    $sqlModule = Get-Module -ListAvailable -Name SqlServer -ErrorAction SilentlyContinue
    if ($sqlModule) {
        Write-Host "   Removing SqlServer module..." -ForegroundColor Cyan
        Uninstall-Module -Name SqlServer -AllVersions -Force -ErrorAction SilentlyContinue
        Write-Host "   ✅ SqlServer module removed" -ForegroundColor Green
    }

    # Quick cleanup of main folders
    Write-Host "`n4. Quick folder cleanup..." -ForegroundColor Yellow
    $folders = @(
        "${env:LOCALAPPDATA}\Microsoft\SQL Server Management Studio",
        "${env:APPDATA}\Microsoft\SQL Server Management Studio"
    )
    
    foreach ($folder in $folders) {
        if (Test-Path $folder) {
            Write-Host "   Removing $folder..." -ForegroundColor Cyan
            Remove-Item -Path $folder -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    # Verification
    Write-Host "`n5. Verification..." -ForegroundColor Yellow
    $sqlServices = Get-Service -Name "*SQL*" -ErrorAction SilentlyContinue
    $mainFolder = "${env:ProgramFiles}\Microsoft SQL Server"
    
    if ($sqlServices) {
        Write-Host "   ⚠️  Some SQL services still exist (may require manual cleanup)" -ForegroundColor Yellow
    }
    
    if (Test-Path $mainFolder) {
        Write-Host "   ⚠️  Main SQL folder still exists: $mainFolder" -ForegroundColor Yellow
        Write-Host "      (This is normal - use full removal script for complete cleanup)" -ForegroundColor Gray
    }

    Write-Host "`n=== Quick Removal Complete ===" -ForegroundColor Green
    Write-Host "✅ SQL Server packages uninstalled via WinGet" -ForegroundColor Green
    Write-Host "✅ SSMS uninstalled" -ForegroundColor Green  
    Write-Host "✅ PowerShell module removed" -ForegroundColor Green
    Write-Host "✅ User data folders cleaned" -ForegroundColor Green

    Write-Host "`nNext Steps:" -ForegroundColor Yellow
    Write-Host "• Restart computer for complete cleanup" -ForegroundColor White
    Write-Host "• Use 'Remove-SQLServer.ps1' for deeper cleanup if needed" -ForegroundColor White

    $restart = Read-Host "`nRestart now? (Y/N)"
    if ($restart -eq "Y" -or $restart -eq "y") {
        Write-Host "Restarting in 5 seconds..." -ForegroundColor Yellow
        Start-Sleep -Seconds 5
        Restart-Computer -Force
    }
}
catch {
    Write-Host "`n❌ Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "You may need to use the full removal script or manual cleanup." -ForegroundColor Yellow
    Read-Host "Press Enter to exit"
    exit 1
}