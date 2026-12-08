
$ErrorActionPreference = "Stop"

Write-Host "`n=== MULTI-SITE PLATFORM V2 REBUILD ===" -ForegroundColor Cyan

Write-Host "`n[1/2] Cleaning existing V2 resources..." -ForegroundColor Yellow

& "$PSScriptRoot\destroy.ps1"

if ($LASTEXITCODE -ne 0) {
    throw "Cleanup failed."
}

Write-Host "`n[2/2] Deploying platform from configuration..." -ForegroundColor Yellow

& "$PSScriptRoot\deploy.ps1"

if ($LASTEXITCODE -ne 0) {
    throw "Deployment failed."
}

Write-Host "`n=== COMPLETE REBUILD SUCCESSFUL ===" -ForegroundColor Green
