$ErrorActionPreference = "Stop"

$namespace = "multisite-v2"
$deployment = "lahore-app"
$selector = "app=lahore-app"

Write-Host "`n=== KUBERNETES SELF-HEALING TEST ===" -ForegroundColor Cyan

$readyBefore = kubectl get deployment $deployment -n $namespace -o jsonpath='{.status.readyReplicas}'
if ($LASTEXITCODE -ne 0 -or [int]$readyBefore -ne 2) {
    throw "Precondition failed: Lahore deployment does not have 2 Ready replicas."
}

$oldPod = kubectl get pods -n $namespace -l $selector -o jsonpath='{.items[0].metadata.name}'
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($oldPod)) {
    throw "Could not identify a Lahore pod."
}

Write-Host "Ready replicas before test: $readyBefore" -ForegroundColor Green
Write-Host "Deleting pod: $oldPod" -ForegroundColor Yellow

kubectl delete pod $oldPod -n $namespace --wait=true
if ($LASTEXITCODE -ne 0) {
    throw "Could not delete the selected test pod."
}

$newPod = $null
$deadline = (Get-Date).AddSeconds(180)

while ((Get-Date) -lt $deadline) {
    $podNamesText = kubectl get pods -n $namespace -l $selector -o jsonpath='{.items[*].metadata.name}' 2>$null
    if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($podNamesText)) {
        $podNames = $podNamesText.Trim().Split(' ', [System.StringSplitOptions]::RemoveEmptyEntries)
        $candidate = $podNames | Where-Object { $_ -ne $oldPod } | Select-Object -First 1

        if ($candidate) {
            $phase = kubectl get pod $candidate -n $namespace -o jsonpath='{.status.phase}' 2>$null
           
$ready = kubectl get pod $candidate -n $namespace -o 'jsonpath={.status.containerStatuses[0].ready}' 2>$null
            if ($phase -eq "Running" -and $ready -eq "True") {
                $newPod = $candidate
                break
            }
        }
    }
    Start-Sleep -Seconds 3
}

if (-not $newPod) {
    kubectl get pods -n $namespace -l $selector
    throw "Self-healing test timed out: replacement pod did not become Ready."
}

$readyAfter = kubectl get deployment $deployment -n $namespace -o jsonpath='{.status.readyReplicas}'
if ($LASTEXITCODE -ne 0 -or [int]$readyAfter -ne 2) {
    kubectl get pods -n $namespace -l $selector
    throw "Replacement appeared, but Deployment did not return to 2 Ready replicas."
}

Write-Host "`nDeleted pod: $oldPod" -ForegroundColor Yellow
Write-Host "Replacement pod: $newPod" -ForegroundColor Green
Write-Host "Ready replicas after test: $readyAfter/2" -ForegroundColor Green
Write-Host "`n=== SELF-HEALING TEST PASSED ===" -ForegroundColor Green
kubectl get pods -n $namespace -l $selector
