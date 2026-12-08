
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$composeFile = "$root\infrastructure\compose.yaml"
$kubernetesFile = "$root\kubernetes\platform.yaml"

Write-Host "`n=== MULTI-SITE PLATFORM V2 DEPLOYMENT ===" -ForegroundColor Cyan

# 1. Deploy Docker infrastructure
Write-Host "`n[1/5] Deploying Docker infrastructure..." -ForegroundColor Yellow

docker compose -f $composeFile up -d
if ($LASTEXITCODE -ne 0) {
    throw "Docker Compose deployment failed."
}

# 2. Wait for router health
Write-Host "`n[2/5] Checking central router health..." -ForegroundColor Yellow

$healthy = $false

for ($i = 0; $i -lt 30; $i++) {
    $health = docker inspect v2-central-router --format "{{.State.Health.Status}}"

    if ($LASTEXITCODE -ne 0) {
        throw "Could not inspect central router."
    }

    if ($health.Trim() -eq "healthy") {
        $healthy = $true
        break
    }

    Start-Sleep -Seconds 2
}

if (-not $healthy) {
    throw "Central router did not become healthy."
}

$forwarding = docker exec v2-central-router sysctl -n net.ipv4.ip_forward

if ($LASTEXITCODE -ne 0 -or $forwarding.Trim() -ne "1") {
    throw "Router IP forwarding is not enabled."
}

Write-Host "Router healthy; IP forwarding enabled." -ForegroundColor Green

# 3. Deploy Kubernetes
Write-Host "`n[3/5] Deploying Kubernetes platform..." -ForegroundColor Yellow

kubectl apply -f $kubernetesFile
if ($LASTEXITCODE -ne 0) {
    throw "Kubernetes deployment failed."
}

$deployments = @("lahore-app", "islamabad-app", "karachi-app")

foreach ($deployment in $deployments) {
    kubectl rollout status "deployment/$deployment" -n multisite-v2 --timeout=180s

    if ($LASTEXITCODE -ne 0) {
        throw "Deployment rollout failed: $deployment"
    }
}

Write-Host "All Kubernetes deployments are ready." -ForegroundColor Green

# 4. Test inter-site HTTP connectivity
Write-Host "`n[4/5] Testing inter-site HTTP connectivity..." -ForegroundColor Yellow

function Test-HttpRoute {
    param(
        [string]$Source,
        [string]$Destination,
        [string]$Site
    )

    docker exec $Source sh -c "wget -q -O /dev/null http://$Destination"

    if ($LASTEXITCODE -ne 0) {
        throw "HTTP connectivity failed: $Source -> $Destination"
    }

    Write-Host "$Site HTTP connectivity: PASS" -ForegroundColor Green
}

Test-HttpRoute "v2-lahore" "10.20.2.10" "Lahore -> Islamabad"
Test-HttpRoute "v2-lahore" "10.20.3.10" "Lahore -> Karachi"
Test-HttpRoute "v2-islamabad" "10.20.1.10" "Islamabad -> Lahore"
Test-HttpRoute "v2-islamabad" "10.20.3.10" "Islamabad -> Karachi"
Test-HttpRoute "v2-karachi" "10.20.1.10" "Karachi -> Lahore"
Test-HttpRoute "v2-karachi" "10.20.2.10" "Karachi -> Islamabad"

# 5. Final status
Write-Host "`n[5/5] Final deployment status..." -ForegroundColor Yellow

kubectl get deployments,pods,services -n multisite-v2

if ($LASTEXITCODE -ne 0) {
    throw "Could not retrieve Kubernetes status."
}

Write-Host "`n=== DEPLOYMENT AND CONNECTIVITY CHECKS PASSED ===" -ForegroundColor Green
