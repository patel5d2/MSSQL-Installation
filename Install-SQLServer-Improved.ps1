#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Improved script to install SQL Server Developer Edition and SSMS
    
.DESCRIPTION
    This script checks for WinGet, installs SQL Server 2022 Developer Edition 
    and SSMS, then configures SQL authentication with the sa account.
    
.NOTES
    Run this script as Administrator
#>

# Ensure script stops on error
$ErrorActionPreference = "Stop"

Write-Host "=== SQL Server Installation Script ===" -ForegroundColor Green

# Function to install winget if missing
function Ensure-Winget {
    Write-Host "Checking for WinGet..." -ForegroundColor Yellow
    
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "WinGet not found. Installing App Installer..." -ForegroundColor Yellow
        
        try {
            # Use more reliable method to install WinGet
            $tempPath = Join-Path $env:TEMP "AppInstaller.msixbundle"
            Invoke-WebRequest -Uri "https://aka.ms/getwinget" -OutFile $tempPath -UseBasicParsing
            Add-AppxPackage -Path $tempPath
            Remove-Item $tempPath -Force -ErrorAction SilentlyContinue
            
            # Wait and verify
            Start-Sleep -Seconds 5
            if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
                throw "WinGet installation failed - command not available"
            }
            
            Write-Host "✅ WinGet installed successfully." -ForegroundColor Green
        }
        catch {
            Write-Host "❌ Failed to install WinGet: $($_.Exception.Message)" -ForegroundColor Red
            throw
        }
    }
    else {
        $version = winget --version
        Write-Host "✅ WinGet already installed. Version: $version" -ForegroundColor Green
    }
}

# Install SQL Server and SSMS
function Install-SQL {
    Write-Host "Installing SQL Server components..." -ForegroundColor Yellow
    
    try {
        # Update sources first
        Write-Host "Updating WinGet sources..." -ForegroundColor Cyan
        winget source update --disable-interactivity
        
        # Install SQL Server 2022 Developer Edition (more current than 2019)
        Write-Host "Installing Microsoft SQL Server 2022 Developer Edition..." -ForegroundColor Cyan
        winget install -e --id Microsoft.SQLServer.2022.Developer --silent --accept-source-agreements --accept-package-agreements --disable-interactivity
        
        if ($LASTEXITCODE -ne 0) {
            throw "SQL Server installation failed with exit code: $LASTEXITCODE"
        }
        Write-Host "✅ SQL Server 2022 installed successfully." -ForegroundColor Green

        # Install SSMS
        Write-Host "Installing SQL Server Management Studio (SSMS)..." -ForegroundColor Cyan
        winget install -e --id Microsoft.SQLServerManagementStudio --silent --accept-source-agreements --accept-package-agreements --disable-interactivity
        
        if ($LASTEXITCODE -ne 0) {
            throw "SSMS installation failed with exit code: $LASTEXITCODE"
        }
        Write-Host "✅ SSMS installed successfully." -ForegroundColor Green
    }
    catch {
        Write-Host "❌ Failed to install SQL Server components: $($_.Exception.Message)" -ForegroundColor Red
        throw
    }
}

# Configure SA password with better error handling
function Set-SA-Password {
    Write-Host "Configuring SQL Server authentication..." -ForegroundColor Yellow
    
    try {
        # Install SqlServer module if not present
        if (-not (Get-Module -ListAvailable -Name SqlServer)) {
            Write-Host "Installing SqlServer PowerShell module..." -ForegroundColor Cyan
            Install-Module -Name SqlServer -Force -Scope CurrentUser -AllowClobber
        }
        Import-Module SqlServer -Force

        # Start SQL Server service with retry logic
        Write-Host "Starting SQL Server service..." -ForegroundColor Cyan
        $maxAttempts = 10
        $attempt = 0
        
        do {
            $attempt++
            try {
                Start-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
                $service = Get-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
                
                if ($service -and $service.Status -eq 'Running') {
                    Write-Host "✅ SQL Server service is running." -ForegroundColor Green
                    break
                }
            }
            catch {
                Write-Host "⚠️  Attempt $attempt to start SQL Server service..." -ForegroundColor Yellow
            }
            
            if ($attempt -ge $maxAttempts) {
                throw "SQL Server service failed to start after $maxAttempts attempts"
            }
            
            Start-Sleep -Seconds 15
        } while ($attempt -lt $maxAttempts)

        # Wait for SQL Server to be fully ready
        Write-Host "Waiting for SQL Server to be ready..." -ForegroundColor Cyan
        Start-Sleep -Seconds 20

        # Test connection first
        Write-Host "Testing connection to SQL Server..." -ForegroundColor Cyan
        $testResult = Invoke-Sqlcmd -Query "SELECT @@VERSION" -ServerInstance "localhost" -TrustServerCertificate
        
        if ($testResult) {
            Write-Host "✅ Successfully connected to SQL Server" -ForegroundColor Green
        }

        # Configure mixed mode authentication and SA account
        Write-Host "Enabling SQL Server Authentication and configuring SA account..." -ForegroundColor Cyan
        
        $configQuery = @"
-- Enable SQL Server Authentication (Mixed Mode)
EXEC xp_instance_regwrite N'HKEY_LOCAL_MACHINE', 
    N'Software\Microsoft\MSSQLServer\MSSQLServer', 
    N'LoginMode', REG_DWORD, 2;

-- Enable SA login and set password
ALTER LOGIN sa ENABLE;
ALTER LOGIN sa WITH PASSWORD = 'Kdp0$8950', CHECK_POLICY = OFF, CHECK_EXPIRATION = OFF;
"@
        
        Invoke-Sqlcmd -Query $configQuery -ServerInstance "localhost" -TrustServerCertificate
        
        # Restart SQL Server to apply authentication changes
        Write-Host "Restarting SQL Server to apply authentication changes..." -ForegroundColor Cyan
        Restart-Service -Name MSSQLSERVER -Force
        Start-Sleep -Seconds 20

        # Test SQL Authentication
        Write-Host "Testing SQL Server Authentication..." -ForegroundColor Cyan
        $authTest = Invoke-Sqlcmd -Query "SELECT 'SQL Auth OK' AS Result, SYSTEM_USER AS User" -ServerInstance "localhost" -Username "sa" -Password "Kdp0$8950" -TrustServerCertificate
        
        if ($authTest) {
            Write-Host "✅ SQL Server Authentication configured successfully!" -ForegroundColor Green
            Write-Host "   SA account is enabled and password is set." -ForegroundColor Green
        }
    }
    catch {
        Write-Host "❌ Failed to configure SQL Server authentication: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "   You may need to configure authentication manually in SSMS." -ForegroundColor Yellow
        throw
    }
}

# Display final summary
function Show-Summary {
    Write-Host "`n=== Installation Complete ===" -ForegroundColor Green
    Write-Host "✅ SQL Server 2022 Developer Edition" -ForegroundColor Green
    Write-Host "✅ SQL Server Management Studio (SSMS)" -ForegroundColor Green
    Write-Host "✅ SQL Server Authentication Enabled" -ForegroundColor Green
    Write-Host "✅ SA Account Configured" -ForegroundColor Green
    
    Write-Host "`nConnection Details:" -ForegroundColor Yellow
    Write-Host "   Server: localhost" -ForegroundColor White
    Write-Host "   Windows Auth: Available" -ForegroundColor White  
    Write-Host "   SQL Auth: sa / Kdp0`$8950" -ForegroundColor White
    
    Write-Host "`nNext: Open SQL Server Management Studio and connect!" -ForegroundColor Cyan
}

# Main execution with better error handling
try {
    Write-Host "Starting installation process..." -ForegroundColor Cyan
    
    # Verify running as administrator
    $currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "This script must be run as Administrator. Please restart PowerShell as Administrator."
    }
    
    # Execute main functions
    Ensure-Winget
    Install-SQL
    Set-SA-Password
    Show-Summary
    
    Write-Host "`n🎉 Installation completed successfully!" -ForegroundColor Green
}
catch {
    Write-Host "`n❌ Installation failed!" -ForegroundColor Red
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "`nTroubleshooting tips:" -ForegroundColor Yellow
    Write-Host "1. Ensure you're running as Administrator" -ForegroundColor White
    Write-Host "2. Check your internet connection" -ForegroundColor White
    Write-Host "3. Restart the computer and try again" -ForegroundColor White
    Write-Host "4. Check Windows Update is current" -ForegroundColor White
    
    Read-Host -Prompt "Press Enter to exit"
    exit 1
}