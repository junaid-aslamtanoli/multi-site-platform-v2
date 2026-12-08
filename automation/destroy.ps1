
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$composeFile = "$root\infrastructure\compose.yaml"

Write-Host "`n=== CLEANING PROJECT V2 ===" -ForegroundColor Cyan

# Delete only V2 Kubernetes namespace
Write-Host "`n[1/2] Removing Kubernetes resources..." -ForegroundColor Yellow

kubectl delete namespace multisite-v2 --ignore-not-found --wait=true --timeout=180s

if ($LASTEXITCODE -ne 0) {
    throw "Kubernetes namespace cleanup failed."
}

# Remove only this Compose project's resources
Write-Host "`n[2/2] Removing Docker infrastructure..." -ForegroundColor Yellow

docker compose -f $composeFile down

if ($LASTEXITCODE -ne 0) {
    throw "Docker Compose cleanup failed."
}

Write-Host "`nProject V2 resources successfully removed." -ForegroundColor Green
