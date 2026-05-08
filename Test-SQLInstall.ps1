# Test version - validates script functionality without installing
# This script tests the logic and functions without actually installing SQL Server

$ErrorActionPreference = "Continue"  # Continue on errors for testing

Write-Host "=== Testing SQL Server Installation Script ===" -ForegroundColor Green

# Test 1: Check if WinGet is available
Write-Host "`n1. Testing WinGet detection..." -ForegroundColor Yellow
try {
    $wingetCheck = Get-Command winget -ErrorAction SilentlyContinue
    if ($wingetCheck) {
        $version = winget --version
        Write-Host "   ✅ WinGet found. Version: $version" -ForegroundColor Green
    } else {
        Write-Host "   ⚠️  WinGet not found - would install App Installer" -ForegroundColor Yellow
    }
} catch {
    Write-Host "   ❌ Error checking WinGet: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 2: Check administrator privileges
Write-Host "`n2. Testing Administrator check..." -ForegroundColor Yellow
try {
    $currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    
    if ($isAdmin) {
        Write-Host "   ✅ Running as Administrator" -ForegroundColor Green
    } else {
        Write-Host "   ⚠️  Not running as Administrator - script would exit" -ForegroundColor Yellow
    }
} catch {
    Write-Host "   ❌ Error checking admin privileges: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 3: Check if SQL Server is already installed
Write-Host "`n3. Testing SQL Server detection..." -ForegroundColor Yellow
try {
    $sqlService = Get-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
    if ($sqlService) {
        Write-Host "   ✅ SQL Server service found. Status: $($sqlService.Status)" -ForegroundColor Green
    } else {
        Write-Host "   ℹ️  SQL Server not installed - ready for installation" -ForegroundColor Cyan
    }
} catch {
    Write-Host "   ❌ Error checking SQL Server: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 4: Check SqlServer PowerShell module availability
Write-Host "`n4. Testing SqlServer PowerShell module..." -ForegroundColor Yellow
try {
    $sqlModule = Get-Module -ListAvailable -Name SqlServer
    if ($sqlModule -and $sqlModule.Count -gt 0) {
        Write-Host "   ✅ SqlServer module available. Version: $($sqlModule[0].Version)" -ForegroundColor Green
    } else {
        Write-Host "   ℹ️  SqlServer module not found - would install during script execution" -ForegroundColor Cyan
    }
} catch {
    Write-Host "   ❌ Error checking SqlServer module: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 5: Test WinGet package availability
Write-Host "`n5. Testing WinGet package availability..." -ForegroundColor Yellow
try {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-Host "   Testing SQL Server 2022 Developer package..." -ForegroundColor Cyan
        $sqlPackage = winget search --id Microsoft.SQLServer.2022.Developer --exact 2>$null
        if ($sqlPackage -and $sqlPackage -match "Microsoft.SQLServer.2022.Developer") {
            Write-Host "   ✅ SQL Server 2022 Developer package available" -ForegroundColor Green
        } else {
            Write-Host "   ⚠️  SQL Server 2022 Developer package not found in WinGet" -ForegroundColor Yellow
        }
        
        Write-Host "   Testing SSMS package..." -ForegroundColor Cyan
        $ssmsPackage = winget search --id Microsoft.SQLServerManagementStudio --exact 2>$null
        if ($ssmsPackage -and $ssmsPackage -match "Microsoft.SQLServerManagementStudio") {
            Write-Host "   ✅ SSMS package available" -ForegroundColor Green
        } else {
            Write-Host "   ⚠️  SSMS package not found in WinGet" -ForegroundColor Yellow
        }
    } else {
        Write-Host "   ⚠️  WinGet not available - cannot test package availability" -ForegroundColor Yellow
    }
} catch {
    Write-Host "   ❌ Error testing WinGet packages: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 6: Test internet connectivity
Write-Host "`n6. Testing internet connectivity..." -ForegroundColor Yellow
try {
    $connection = Test-NetConnection -ComputerName "8.8.8.8" -Port 53 -InformationLevel Quiet
    if ($connection) {
        Write-Host "   ✅ Internet connectivity verified" -ForegroundColor Green
    } else {
        Write-Host "   ❌ No internet connectivity - installations will fail" -ForegroundColor Red
    }
} catch {
    Write-Host "   ❌ Error testing connectivity: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 7: Validate script syntax
Write-Host "`n7. Testing script syntax..." -ForegroundColor Yellow
$scripts = @(
    "C:\Users\user\Desktop\Install-SQLServer-Improved.ps1",
    "C:\Users\user\Desktop\Install-SQLServer-Enhanced.ps1"
)

foreach ($scriptPath in $scripts) {
    try {
        if (Test-Path $scriptPath) {
            $scriptContent = Get-Content $scriptPath -Raw
            [scriptblock]::Create($scriptContent) | Out-Null
            Write-Host "   ✅ Syntax OK: $(Split-Path $scriptPath -Leaf)" -ForegroundColor Green
        } else {
            Write-Host "   ⚠️  Script not found: $(Split-Path $scriptPath -Leaf)" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "   ❌ Syntax error in $(Split-Path $scriptPath -Leaf): $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host "`n=== Test Summary ===" -ForegroundColor Green
Write-Host "Prerequisites check complete. Review any warnings above." -ForegroundColor Cyan
Write-Host "If all tests show ✅, the installation scripts should work properly." -ForegroundColor Cyan

if (-not $isAdmin) {
    Write-Host "`n⚠️  IMPORTANT: The installation scripts must be run as Administrator!" -ForegroundColor Yellow -BackgroundColor Black
}

Write-Host "`nTo run the installation script:" -ForegroundColor Yellow
Write-Host "1. Right-click PowerShell and 'Run as Administrator'" -ForegroundColor White
Write-Host "2. Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser" -ForegroundColor White
Write-Host "3. .\Install-SQLServer-Improved.ps1" -ForegroundColor White