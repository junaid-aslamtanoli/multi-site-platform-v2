# Deployment and Automation Guide

## Environment

This project was developed on Windows using PowerShell, Docker Desktop, Docker Compose, and Docker Desktop Kubernetes. The Kubernetes context used during testing had one node named `desktop-control-plane`.

## Deploy the platform

Run from the repository root:

```powershell
.\automation\deploy.ps1
```

The script starts the Docker Compose router and three site NGINX containers, polls router health, verifies `net.ipv4.ip_forward=1`, applies the Kubernetes manifest, waits for all three Deployments, tests all six directed cross-site HTTP paths, and prints Kubernetes status.

## Clean rebuild

```powershell
.\automation\rebuild.ps1
```

The rebuild calls `destroy.ps1`, waits for namespace deletion, runs `docker compose down` for the V2 Compose file, and then calls `deploy.ps1`.

**Scope:** the Compose file uses `v2-` container/network names and Kubernetes resources are in namespace `multisite-v2`. Do not replace this scoped cleanup with global Docker prune commands.

## Destroy V2 resources only

```powershell
.\automation\destroy.ps1
```

This deletes namespace `multisite-v2` and resources belonging to this Compose project. It does not intentionally remove the previous project or unrelated Docker containers.

## Self-healing / pod replacement test

Run:

```powershell
.\automation\test-self-healing.ps1
```

The script records one current Lahore pod name, deletes that pod, waits for a different pod to become Ready, and verifies the Deployment returns to two Ready replicas.

Expected behavior: the deleted pod terminates, the ReplicaSet notices the replica count is below the desired count, Kubernetes creates a replacement pod, and the replacement becomes Ready.

This demonstrates pod-level self-healing only. It does not demonstrate recovery from a Kubernetes node failure because the cluster currently has one node.

## Troubleshooting

```powershell
kubectl get pods -n multisite-v2
kubectl describe deployment lahore-app -n multisite-v2
kubectl get events -n multisite-v2 --sort-by=.lastTimestamp
```

### Check router and routes

```powershell
docker inspect v2-central-router --format "{{.State.Health.Status}}"
docker exec v2-central-router sysctl net.ipv4.ip_forward
docker exec v2-lahore ip route
docker exec v2-islamabad ip route
docker exec v2-karachi ip route
```

### Access a Kubernetes Service locally

Run port-forward in one PowerShell window and keep it open:

```powershell
kubectl port-forward -n multisite-v2 service/lahore-service 8080:80
```

Open `http://localhost:8080` in a browser. Use another PowerShell window for additional commands. Stop port-forward with `Ctrl+C` when finished.
