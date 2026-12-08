# Multi-Site Automated Platform V2

A local proof-of-concept for a three-site network and a Kubernetes-hosted web platform, deployed and rebuilt using code.

## Project goal

Build a resilient multi-site network and a Kubernetes-based platform that can be deployed and rebuilt from configuration and automation scripts.

## Implemented architecture

- Three isolated Docker bridge networks representing Lahore, Islamabad, and Karachi.
- One central Linux router connected to all three networks.
- Static routes on each site container, with IPv4 forwarding enabled on the router.
- Three Kubernetes Deployments, each running two NGINX replicas.
- Three Kubernetes NodePort Services.
- PowerShell scripts for deployment, cleanup, rebuild, and self-healing verification.

## Repository structure

```text
multi-site-platform-v2/
├── automation/
│   ├── deploy.ps1
│   ├── destroy.ps1
│   ├── rebuild.ps1
│   └── test-self-healing.ps1
├── docs/
│   ├── architecture.mmd
│   ├── DEPLOYMENT.md
│   └── NETWORK-AND-TESTING.md
├── infrastructure/
│   └── compose.yaml
├── kubernetes/
│   └── platform.yaml
├── .gitignore
└── README.md
```

## Network addressing

| Site | Docker subnet | Router interface | Site server |
|---|---|---|---|
| Lahore | `10.20.1.0/24` | `10.20.1.254` | `10.20.1.10` |
| Islamabad | `10.20.2.0/24` | `10.20.2.254` | `10.20.2.10` |
| Karachi | `10.20.3.0/24` | `10.20.3.254` | `10.20.3.10` |

The site containers use static routes for the two remote site subnets via their local router interface.

## Kubernetes platform

| Site workload | Deployment | Replicas | Service | NodePort |
|---|---|---:|---|---:|
| Lahore | `lahore-app` | 2 | `lahore-service` | 30120 |
| Islamabad | `islamabad-app` | 2 | `islamabad-service` | 30121 |
| Karachi | `karachi-app` | 2 | `karachi-service` | 30122 |

The current environment uses Docker Desktop Kubernetes with one node (`desktop-control-plane`). The three Deployments provide replica-level redundancy within this single-node cluster; this is not production multi-node high availability.

## Requirements

- Windows with PowerShell
- Docker Desktop with Docker Compose
- Docker Desktop Kubernetes enabled
- `kubectl` configured for the Docker Desktop cluster
- Git

## Deploy

From the repository root:

```powershell
.\automation\deploy.ps1
```

The deployment script starts the Docker Compose network infrastructure, waits for the central router health check, verifies IPv4 forwarding, applies the Kubernetes manifest, waits for all three Deployments to roll out, tests all six directed HTTP paths between the three Docker site servers, and prints Kubernetes workload and service status.

## Rebuild from configuration

```powershell
.\automation\rebuild.ps1
```

This removes the `multisite-v2` Kubernetes namespace and this Compose project's resources, then deploys them again. It is scoped to V2 resource names and does not target the earlier project or unrelated containers.

## Self-healing test

After deployment:

```powershell
.\automation\test-self-healing.ps1
```

The test deletes one Lahore application pod and checks that the Deployment controller creates a replacement and restores two Ready replicas. This is a test of pod replacement on the existing single node, not node-failure recovery. Run it and record its actual output before claiming the test has passed.

## Manual verification commands

```powershell
docker inspect v2-central-router --format "{{.State.Health.Status}}"
docker exec v2-central-router sysctl net.ipv4.ip_forward
docker exec v2-lahore ping -c 4 10.20.2.10
docker exec v2-lahore ping -c 4 10.20.3.10
kubectl get deployments,pods,services -n multisite-v2
```

For local browser access to a Kubernetes Service, use port-forwarding in one PowerShell window:

```powershell
kubectl port-forward -n multisite-v2 service/lahore-service 8080:80
```

Then open `http://localhost:8080` in a browser. Repeat with ports `8081` and `8082` for Islamabad and Karachi.

## Test evidence recorded during implementation

- Router health check returned `healthy`.
- `net.ipv4.ip_forward` returned `1`.
- Lahore-to-Islamabad and Lahore-to-Karachi ping tests each received 4/4 replies (0% packet loss).
- Cross-site HTTP requests between all six directed site pairs returned the NGINX welcome page / successful HTTP response.
- Kubernetes Services had two pod endpoints each.
- Kubernetes Deployments reached `2/2` Ready replicas (six pods total).
- The automated deployment script completed with all six HTTP checks marked `PASS`.
- The clean rebuild script removed and recreated the V2 Docker networks/containers and Kubernetes namespace, then repeated deployment and six HTTP checks successfully.

Run the self-healing script and record its output before claiming that test as completed.

## Limitations and future improvements

- **Single-node Kubernetes:** all six replicas run on one Docker Desktop Kubernetes node. There is no node-level high availability or protection against loss of that node.
- **Local lab environment:** Docker Desktop networking is a development simulation, not three physically separate sites or a production WAN.
- **NGINX demo workload:** each application currently serves the default NGINX welcome page; no business application or persistent data layer is deployed.
- **Router policy:** this lab enables IPv4 forwarding and static routes. A production design should add explicit firewall/forwarding policy, monitoring, and security hardening.
- **NodePort access:** local host access was verified using `kubectl port-forward`; direct Windows `localhost:30120–30122` access did not work in this environment.
- **Disaster recovery:** the rebuild script recreates resources from local configuration, but does not provide remote backups, multi-node failover, or cross-cluster recovery.

## Architecture diagram

See [`docs/architecture.mmd`](docs/architecture.mmd) for the editable Mermaid architecture diagram.

## Detailed documentation

- [Deployment and automation](docs/DEPLOYMENT.md)
- [Network design and testing](docs/NETWORK-AND-TESTING.md)
