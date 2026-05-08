#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Enhanced script to install SQL Server Developer Edition and SSMS with improved error handling and security.

.DESCRIPTION
    This script:
    - Checks for and installs WinGet if needed
    - Installs SQL Server Developer Edition 2022 (latest version)
    - Installs SQL Server Management Studio (SSMS)
    - Configures SQL Server with Windows Authentication and optional SQL Authentication
    - Includes comprehensive error handling and logging

.NOTES
    Run this script as Administrator
    Author: Enhanced version
    Version: 2.0
#>

# Ensure script stops on error and shows verbose output
$ErrorActionPreference = "Stop"
$VerbosePreference = "Continue"

# Set up logging
$LogFile = Join-Path $env:TEMP "SQLServer-Installation-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
Start-Transcript -Path $LogFile -Append

Write-Host "=== SQL Server Installation Script ===" -ForegroundColor Green
Write-Host "Log file: $LogFile" -ForegroundColor Yellow

# Function to write timestamped messages
function Write-LogMessage {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] [$Level] $Message"
    Write-Host $logMessage
}

# Function to test internet connectivity
function Test-InternetConnection {
    Write-LogMessage "Testing internet connectivity..."
    try {
        $response = Test-NetConnection -ComputerName "8.8.8.8" -Port 53 -InformationLevel Quiet
        if (-not $response) {
            throw "No internet connection available"
        }
        Write-LogMessage "Internet connection verified"
    }
    catch {
        Write-LogMessage "Internet connection test failed: $($_.Exception.Message)" "ERROR"
        throw
    }
}

# Enhanced function to install winget
function Ensure-Winget {
    Write-LogMessage "Checking for WinGet..."
    
    try {
        $wingetVersion = winget --version
        Write-LogMessage "WinGet already installed. Version: $wingetVersion"
        return
    }
    catch {
        Write-LogMessage "WinGet not found. Proceeding with installation..."
    }

    try {
        Write-LogMessage "Installing App Installer (WinGet)..."
        
        # Download the latest App Installer
        $tempPath = Join-Path $env:TEMP "AppInstaller.msixbundle"
        $licenseePath = Join-Path $env:TEMP "License1.xml"
        
        # Download App Installer bundle and license
        Invoke-WebRequest -Uri "https://aka.ms/getwinget" -OutFile $tempPath -UseBasicParsing
        Invoke-WebRequest -Uri "https://github.com/microsoft/winget-cli/releases/download/v1.6.2771/b0a0692da1034339b76dce1c298a1e42_License1.xml" -OutFile $licenseePath -UseBasicParsing
        
        # Install with license
        Add-AppxProvisionedPackage -Online -PackagePath $tempPath -LicensePath $licenseePath -Verbose
        
        # Clean up
        Remove-Item $tempPath -Force -ErrorAction SilentlyContinue
        Remove-Item $licenseePath -Force -ErrorAction SilentlyContinue
        
        # Verify installation
        Start-Sleep -Seconds 5
        $wingetVersion = winget --version
        Write-LogMessage "WinGet installed successfully. Version: $wingetVersion"
    }
    catch {
        Write-LogMessage "Failed to install WinGet: $($_.Exception.Message)" "ERROR"
        throw
    }
}

# Enhanced function to install SQL Server components
function Install-SQLComponents {
    Write-LogMessage "Starting SQL Server components installation..."
    
    try {
        # Update winget source first
        Write-LogMessage "Updating WinGet sources..."
        winget source update --disable-interactivity

        # Install SQL Server 2022 Developer Edition (latest)
        Write-LogMessage "Installing Microsoft SQL Server 2022 Developer Edition..."
        $sqlInstallResult = winget install -e --id Microsoft.SQLServer.2022.Developer `
            --silent --accept-source-agreements --accept-package-agreements `
            --disable-interactivity

        if ($LASTEXITCODE -ne 0) {
            throw "SQL Server installation failed with exit code: $LASTEXITCODE"
        }
        Write-LogMessage "SQL Server 2022 Developer Edition installed successfully"

        # Install SSMS
        Write-LogMessage "Installing SQL Server Management Studio (SSMS)..."
        $ssmsInstallResult = winget install -e --id Microsoft.SQLServerManagementStudio `
            --silent --accept-source-agreements --accept-package-agreements `
            --disable-interactivity

        if ($LASTEXITCODE -ne 0) {
            throw "SSMS installation failed with exit code: $LASTEXITCODE"
        }
        Write-LogMessage "SQL Server Management Studio installed successfully"
    }
    catch {
        Write-LogMessage "Failed to install SQL Server components: $($_.Exception.Message)" "ERROR"
        throw
    }
}

# Enhanced function to configure SQL Server
function Configure-SQLServer {
    Write-LogMessage "Configuring SQL Server..."
    
    try {
        # Wait for SQL Server service to be available
        Write-LogMessage "Waiting for SQL Server service to start..."
        $maxAttempts = 12
        $attempt = 0
        
        do {
            $attempt++
            try {
                Start-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
                $service = Get-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
                if ($service.Status -eq 'Running') {
                    Write-LogMessage "SQL Server service is running"
                    break
                }
            }
            catch {
                Write-LogMessage "Attempt $attempt failed to start SQL Server service" "WARN"
            }
            
            if ($attempt -ge $maxAttempts) {
                throw "SQL Server service failed to start after $maxAttempts attempts"
            }
            
            Write-LogMessage "Waiting 30 seconds before retry attempt $($attempt + 1)..."
            Start-Sleep -Seconds 30
        } while ($attempt -lt $maxAttempts)

        # Additional wait for SQL Server to be fully ready
        Write-LogMessage "Waiting for SQL Server to be fully ready..."
        Start-Sleep -Seconds 30

        # Install SqlServer PowerShell module if needed
        Write-LogMessage "Ensuring SqlServer PowerShell module is available..."
        if (-not (Get-Module -ListAvailable -Name SqlServer)) {
            Install-Module -Name SqlServer -Force -Scope CurrentUser -AllowClobber
        }
        Import-Module SqlServer -Force

        # Test connection first with Windows Authentication
        Write-LogMessage "Testing connection to SQL Server..."
        $testQuery = "SELECT @@VERSION"
        $result = Invoke-Sqlcmd -Query $testQuery -ServerInstance "localhost" -TrustServerCertificate

        if ($result) {
            Write-LogMessage "Successfully connected to SQL Server"
            Write-LogMessage "SQL Server Version: $($result.Column1)"
        }

        # Configure SQL Server for mixed mode authentication
        Write-LogMessage "Enabling SQL Server Authentication (Mixed Mode)..."
        $configQuery = @"
            -- Enable SQL Server Authentication
            EXEC xp_instance_regwrite N'HKEY_LOCAL_MACHINE', 
                N'Software\Microsoft\MSSQLServer\MSSQLServer', 
                N'LoginMode', REG_DWORD, 2;
            
            -- Enable SA login and set password
            ALTER LOGIN sa ENABLE;
            ALTER LOGIN sa WITH PASSWORD = 'Kdp0`$8950', CHECK_POLICY = OFF, CHECK_EXPIRATION = OFF;
            
            -- Configure server settings
            EXEC sp_configure 'show advanced options', 1;
            RECONFIGURE;
            
            -- Enable remote connections
            EXEC sp_configure 'remote access', 1;
            RECONFIGURE;
            
            -- Hide advanced options again
            EXEC sp_configure 'show advanced options', 0;
            RECONFIGURE;
"@

        Invoke-Sqlcmd -Query $configQuery -ServerInstance "localhost" -TrustServerCertificate
        Write-LogMessage "SQL Server authentication configured successfully"

        # Restart SQL Server service to apply authentication changes
        Write-LogMessage "Restarting SQL Server service to apply changes..."
        Restart-Service -Name MSSQLSERVER -Force
        Start-Sleep -Seconds 30

        # Test SQL Authentication
        Write-LogMessage "Testing SQL Server Authentication..."
        $testSqlAuth = @"
            SELECT 'SQL Authentication test successful' AS TestResult, 
                   SYSTEM_USER AS CurrentUser,
                   @@SERVERNAME AS ServerName
"@

        $sqlAuthResult = Invoke-Sqlcmd -Query $testSqlAuth -ServerInstance "localhost" `
            -Username "sa" -Password "Kdp0`$8950" -TrustServerCertificate

        if ($sqlAuthResult) {
            Write-LogMessage "SQL Authentication test successful"
            Write-LogMessage "Connected as: $($sqlAuthResult.CurrentUser) on server: $($sqlAuthResult.ServerName)"
        }
    }
    catch {
        Write-LogMessage "Failed to configure SQL Server: $($_.Exception.Message)" "ERROR"
        Write-LogMessage "Stack trace: $($_.ScriptStackTrace)" "ERROR"
        throw
    }
}

# Function to display installation summary
function Show-InstallationSummary {
    Write-Host "`n=== Installation Summary ===" -ForegroundColor Green
    
    try {
        # Get SQL Server version and instance info
        $versionQuery = "SELECT @@VERSION AS Version, @@SERVERNAME AS ServerName, SERVERPROPERTY('Edition') AS Edition"
        $versionInfo = Invoke-Sqlcmd -Query $versionQuery -ServerInstance "localhost" -TrustServerCertificate
        
        Write-Host "✅ SQL Server Installation Complete" -ForegroundColor Green
        Write-Host "   Server Name: $($versionInfo.ServerName)" -ForegroundColor Cyan
        Write-Host "   Edition: $($versionInfo.Edition)" -ForegroundColor Cyan
        Write-Host "   Version: $($versionInfo.Version.Split("`n")[0])" -ForegroundColor Cyan
        
        Write-Host "✅ SQL Server Management Studio (SSMS) Installed" -ForegroundColor Green
        Write-Host "✅ SQL Server Authentication Enabled" -ForegroundColor Green
        Write-Host "✅ SA Account Configured" -ForegroundColor Green
        
        Write-Host "`nConnection Information:" -ForegroundColor Yellow
        Write-Host "   Server: localhost (or your computer name)" -ForegroundColor White
        Write-Host "   Windows Authentication: Available" -ForegroundColor White
        Write-Host "   SQL Authentication: sa / Kdp0`$8950" -ForegroundColor White
        
        Write-Host "`nNext Steps:" -ForegroundColor Yellow
        Write-Host "   1. Open SQL Server Management Studio" -ForegroundColor White
        Write-Host "   2. Connect using either Windows or SQL Authentication" -ForegroundColor White
        Write-Host "   3. Start creating your databases!" -ForegroundColor White
        
        Write-Host "`nLog file saved to: $LogFile" -ForegroundColor Gray
    }
    catch {
        Write-LogMessage "Could not retrieve installation summary: $($_.Exception.Message)" "WARN"
    }
}

# Main execution with comprehensive error handling
try {
    Write-LogMessage "Starting SQL Server installation process..."
    
    # Check if running as administrator
    $currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "This script must be run as Administrator. Please restart PowerShell as Administrator."
    }
    
    # Test internet connection
    Test-InternetConnection
    
    # Execute installation steps
    Ensure-Winget
    Install-SQLComponents
    Configure-SQLServer
    
    # Show summary
    Show-InstallationSummary
    
    Write-LogMessage "SQL Server installation completed successfully!" "SUCCESS"
}
catch {
    Write-LogMessage "Installation failed: $($_.Exception.Message)" "ERROR"
    Write-Host "`n❌ Installation Failed" -ForegroundColor Red
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Check the log file for details: $LogFile" -ForegroundColor Yellow
    exit 1
}
finally {
    Stop-Transcript
    Write-Host "`nInstallation log saved to: $LogFile" -ForegroundColor Gray
}