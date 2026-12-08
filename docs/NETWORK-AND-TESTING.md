# Network Design and Test Record

## 1. Topology

The Docker Compose network contains three isolated IPv4 bridge networks. A central router container is attached to all three networks. Each site NGINX container is attached only to its own site network and has static routes for the other two site subnets via the router.

## 2. IP addressing plan

| Site | Subnet | Router IP | Site server IP |
|---|---|---|---|
| Lahore | `10.20.1.0/24` | `10.20.1.254` | `10.20.1.10` |
| Islamabad | `10.20.2.0/24` | `10.20.2.254` | `10.20.2.10` |
| Karachi | `10.20.3.0/24` | `10.20.3.254` | `10.20.3.10` |

The central router has one interface in each subnet. IPv4 forwarding is enabled in the router container.

## 3. Static route design

| Source site | Remote destination | Next hop |
|---|---|---|
| Lahore | `10.20.2.0/24` | `10.20.1.254` |
| Lahore | `10.20.3.0/24` | `10.20.1.254` |
| Islamabad | `10.20.1.0/24` | `10.20.2.254` |
| Islamabad | `10.20.3.0/24` | `10.20.2.254` |
| Karachi | `10.20.1.0/24` | `10.20.3.254` |
| Karachi | `10.20.2.0/24` | `10.20.3.254` |

## 4. Recorded network verification

### Router

Commands:

```powershell
docker inspect v2-central-router --format "{{.State.Health.Status}}"
docker exec v2-central-router sysctl net.ipv4.ip_forward
```

Recorded results: router health `healthy`; IPv4 forwarding `1`.

### ICMP reachability

```powershell
docker exec v2-lahore ping -c 4 10.20.2.10
docker exec v2-lahore ping -c 4 10.20.3.10
```

Recorded results: Lahore to Islamabad and Lahore to Karachi each received 4/4 replies (0% packet loss).

### HTTP reachability

All six directed HTTP paths were tested using `wget` from the site containers:

| Source | Destination | Result |
|---|---|---|
| Lahore | Islamabad | PASS |
| Lahore | Karachi | PASS |
| Islamabad | Lahore | PASS |
| Islamabad | Karachi | PASS |
| Karachi | Lahore | PASS |
| Karachi | Islamabad | PASS |

Each request returned the NGINX welcome-page HTML.

## 5. Kubernetes verification

Namespace: `multisite-v2`

| Deployment | Desired replicas | Verified Ready replicas |
|---|---:|---:|
| `lahore-app` | 2 | 2 |
| `islamabad-app` | 2 | 2 |
| `karachi-app` | 2 | 2 |

Total: six Ready pods.

Services: `lahore-service` NodePort `30120`, `islamabad-service` NodePort `30121`, and `karachi-service` NodePort `30122`.

Service endpoints were confirmed to contain two pod IPs per service. Each application was opened successfully using `kubectl port-forward` and a browser.

Direct Windows host requests to `localhost:30120`, `localhost:30121`, and `localhost:30122` failed in this Docker Desktop environment. Browser verification was therefore performed through `kubectl port-forward`, not by claiming direct NodePort host access.

## 6. Automation and rebuild verification

The PowerShell deployment script completed successfully: Docker Compose services started, router became healthy and forwarding was enabled, Kubernetes Deployments rolled out, all six directed cross-site HTTP checks passed, and six Kubernetes pods were Ready.

The clean rebuild script deleted namespace `multisite-v2`, removed the three V2 Docker bridge networks and four V2 containers, recreated them, recreated the Kubernetes namespace/Deployments/Services, and repeated all six HTTP checks successfully.

## 7. Self-healing test — pending execution

Run `automation/test-self-healing.ps1` and record the actual console result here. Do not mark this test passed until the replacement pod and restored `2/2` Ready replica count are observed.

## 8. Scope and limitations

- Docker networking represents three sites in a local lab; it is not a physical multi-site WAN.
- Kubernetes runs on one Docker Desktop node. Two replicas per Deployment do not provide node-level high availability.
- Pod replacement can be tested, but node failure tolerance cannot be demonstrated on this single-node cluster.
- NGINX is a demonstration workload; application data persistence and production traffic management are outside current scope.
