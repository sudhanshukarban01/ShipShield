# ShipShield

A Jenkins pipeline builds a Spring Boot orders API, checks its quality and security, and promotes one Docker image through staging and simulated production on a local Kind cluster.

**[Verification results and interview notes](docs/verification.md)** · [Pipeline](Jenkinsfile) · [Kubernetes manifests](k8s) · [Postman collection](postman/ShipShield.postman_collection.json)

## Returning to the project

Start Docker Desktop and wait for the existing `shipshield` Kind node to run. From the project root, check both environments without changing anything.

```bash
./scripts/status.sh
```

Expect one ready replica in staging and two in production. The script checks each rollout, calls the Service for readiness, version and orders, and compares the two releases. It uses `~/.kube/shipshield.yaml` independently of your default Kubernetes context.

To try the API, leave this command running in one terminal.

```bash
kubectl --kubeconfig="$HOME/.kube/shipshield.yaml" -n staging port-forward service/shipshield 8083:80
```

Set the Postman collection's `baseUrl` to `http://127.0.0.1:8083` or open [the version endpoint](http://127.0.0.1:8083/api/version). The other GET endpoints include `/actuator/health/readiness`, `/actuator/health/liveness` and `/api/orders`. Stop forwarding with Ctrl+C. For production, use `-n production` and `8084:80`.

## Release path

```mermaid
flowchart TD
    A[GitHub main] --> B[Jenkins checkout and Gitleaks]
    B --> C[Maven tests and JaCoCo]
    C --> D[Trivy dependency and Kubernetes scans]
    D --> E[SonarQube quality gate]
    E --> F[Docker build and Trivy image scan]
    F --> G[Docker Hub digest and Git revision]
    G --> H[Staging rollout and smoke tests]
    H -->|Verified release| I[Production rollout and smoke tests]
    H -->|Failure after update| J[Restore previous staging template]
    I -->|Failure after update| K[Restore previous production template]
    I -->|Passed| L[Archive verification result]
```

| Check | What stops the pipeline |
| --- | --- |
| Gitleaks and Maven | A detected secret, failed test or JaCoCo line coverage below 80% |
| Trivy and SonarQube | Critical dependency or image findings, missing expected scan targets, HIGH or CRITICAL Kubernetes findings, or a failed quality gate |
| Publication | The local image ID differs from the scanned ID, the push fails or the digest is invalid |
| Promotion | Rollout timeout, failed API check or a release record different from the one verified in staging |

The [release script](scripts/release-record.sh) records the registry digest and 12-character Git revision. The [deployment script](scripts/deploy.sh) updates the image and `APP_VERSION` together. It snapshots the previous Pod template, waits for the rollout and calls [three smoke checks](scripts/smoke.sh). If verification fails after an update, it restores the previous template, checks it again and fails the build. A conditional patch prevents rollback from overwriting a newer template.

## Phase 4 · Kubernetes

Read [the Deployment](k8s/app/deployment.yaml) and [the Service](k8s/app/service.yaml) first. The Deployment maintains the requested Pod count. The Service routes port 80 to ready Pods on port 8080. Startup and liveness probes check the application process. Readiness controls traffic. During an update, Kubernetes can start one extra Pod and waits for the replacement to be ready for five seconds before removing the old one.

[Kustomize](k8s/app/kustomization.yaml) combines shared resources with [staging](k8s/staging) and [production](k8s/production) settings. Each namespace has a ConfigMap and a [deployment account](k8s/app/deployer.yaml). Staging can optionally inject the `token` key from a local `shipshield-demo` Secret. The API works without it.

### Fresh cluster only

The existing cluster already has these resources. Applying the bootstrap manifests again after a later release can reset its image. The commands below assume Docker Desktop, Kind, kubectl, Trivy, jq and Bash on the original Apple Silicon setup.

```bash
(
  set -eu
  mkdir -p "$HOME/.kube"
  export KUBECONFIG="$HOME/.kube/shipshield.yaml"
  kind create cluster --name shipshield --config k8s/kind-config.yaml --kubeconfig "$KUBECONFIG" --wait 120s
  test "$(kubectl config current-context)" = kind-shipshield
  ./scripts/scan-manifests.sh
  kubectl apply -f k8s/namespaces.yaml
  kubectl apply -k k8s/staging
  kubectl apply -k k8s/production
  ./scripts/refresh-access.sh
  ./scripts/status.sh
)
```

### Jenkins on this Mac

- The local Jenkins job uses Pipeline from SCM on `main` and polls every two minutes. Changes to the Jenkinsfile and executable scripts take effect in that job once published to the tracked branch. Only trusted code should run on this agent.
- Use Java 17 for Maven, Homebrew JDK 21 for SonarQube, Git, Gitleaks, Trivy, jq, Docker and kubectl. Run `docker compose up -d sonarqube` for the local SonarQube service on port 9001. The project key is `ShipShield`.
- Jenkins uses secret text `sonarqube-token` and username/password `dockerhub-credentials` with a Docker Hub access token. The deployment script accepts the `docker.io/sudhanshukarban/shipshield` repository. Forks need their own repository and bootstrap image.
- **Before a new deployment session**, run `./scripts/refresh-access.sh` as the Kind owner. It requests eight-hour ServiceAccount tokens and writes two private files under `~/.kube/`. Running Pods and `status.sh` continue to work when these expire. Never commit kubeconfigs.
- The local agent shares the owner's macOS account. Each deployer can patch the named Deployment in its namespace and query the named Service proxy. A Deployment patch can change the workload, so treat these credentials as privileged. A shared installation should isolate the agent from owner credentials and enforce workload policy separately.

## Phase 5 · Reliability

Run `./scripts/test-reliability.sh` only on an idle lab with empty staging orders and fresh deployment credentials. It forces a staging rollout timeout, verifies automatic rollback, deletes the empty Pod and waits for its replacement. Expect a temporary staging interruption during Pod replacement. Run `./scripts/status.sh` afterwards.

Both namespaces share one local node. Orders live in each Pod's memory, disappear on replacement and can differ between replicas. Use staging for CRUD demos. This lab demonstrates release automation and recovery within a running cluster. Durable orders and recovery from node loss require additional infrastructure.
