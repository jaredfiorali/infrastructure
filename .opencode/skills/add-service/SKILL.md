---
name: Add Service
description: Add a new service to the Fiorali k3s homelab via a per-service Helm override file, then bump the chart version to deploy.
---

# Add a New Service to Fiorali

**Context window:** 131072 tokens
**Output size:** 32768 tokens

**When to use:** User wants to deploy a new application to their Kubernetes homelab cluster.

**Cluster details (Oct 2025):**
- 10 RPi nodes (5x RPi 4 workers, 5x RPi 5 masters), k3s v1.37.1
- Total cluster memory: ~34GB; most Pi 4s 20-40% memory utilization, Pi 5s 50-65%
- New namespace pattern: individual namespaces per service (e.g., `home-assistant`, `scrypted`)
- 26 active namespaces; services hosted in `downloader`, `monitoring`, `loki`, `longhorn-system`, etc.

**Prerequisites:** 
- Access to `~/Documents/infrastructure`
- Understanding of the service requirements (containers, ports, storage, env vars)

## Workflow

### 1. Create the Namespace (if new)

For new services, create a dedicated namespace:
```bash
kubectl create namespace <service-name> --kubeconfig=~/Documents/infrastructure/kubeconfig
```

### 2. Create the Service Override File

Create a new YAML file in `~/Documents/infrastructure/charts/fiorali/` named after the service:

```bash
cd ~/Documents/infrastructure/charts/fiorali/
touch new-service.yaml
```

### 3. Define Service Values

Write the Helm values override for the service. Most services follow this pattern:

```yaml
replicaCount: 1

image:
  repository: ghcr.io/your-username/new-service
  tag: latest
  pullPolicy: IfNotPresent

service:
  type: ClusterIP
  port: 80
  targetPort: 8080

resources:
  requests:
    cpu: "50m"
    memory: "100Mi"
  limits:
    cpu: "200m"
    memory: "500Mi"

env:
  - name: TZ
    value: "America/New_York"
```

**Resource guidelines based on cluster:**
- CPU-bound services (plex, transmission): request 200m+, limit 500m
- Memory-bound services (home-assistant, dawarich): request 256Mi+, limit 1Gi
- Small services (grafana, gatus): 50m CPU, 100Mi memory is sufficient

### 4. Handle Secrets (if needed)

If the service needs passwords, API keys, or tokens:
1. Store secrets in AWS Parameter Store (use External Secrets Operator)
2. Reference them in the service YAML using secretRef patterns
3. Reference: `external-secrets.yaml` for setup

### 5. Add Ingress (if service needs web access)

Define ingress rules in the service YAML:

```yaml
ingress:
  enabled: true
  className: cloudflared
  hosts:
    - host: "newservice.yourdomain.com"
      paths:
        - path: /
          pathType: Prefix
```

### 6. Add the ArgoCD Application (required)

The override file alone does not deploy — each service also needs an ArgoCD Application that points at it. Create `~/Documents/infrastructure/applications/<service>.yaml` mirroring an existing one (e.g. `ytdl-sub.yaml`):

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: <service>
  namespace: argocd
spec:
  destination:
    namespace: <namespace>
    server: https://kubernetes.default.svc
  project: default
  source:
    chart: fiorali
    helm:
      valueFiles:
      - values.yaml
      - <service>.yaml
    repoURL: ghcr.io/jaredfiorali/helm-charts
    targetRevision: '<chart-version>'   # match charts/fiorali/Chart.yaml
  syncPolicy:
    automated:
      enabled: true
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
    - ServerSideApply=true
```

### 7. Add Monitoring (Gatus → Kromgo → git-sync → README)

For any service with a web UI, add live Uptime + Latency badges. The pipeline is:

**Gatus** (health check) → **Kromgo** (turn Gatus results into metrics) → **git-sync** (fetch metrics, publish JSON + SVG to the `gh-pages` branch) → **README** (render the badges).

The **Gatus key** is the single anchor. Derive it first, then use it verbatim downstream.

`<group-with-hyphens>_<name>` — the endpoint's `group` (spaces → hyphens) + `_` + the endpoint `name`.
Example: `name: metube`, `group: media management` → key `media-management_metube`.

1. **Gatus** — `charts/fiorali/gatus-configmap.yaml`, add an entry under `endpoints:` next to siblings in the same group:
```yaml
- name: <service>
  url: http://<service>.fiora.li/<health-path>
  group: <group>
  conditions: ["[STATUS] == 200"]
```
- Match the service's real health semantics. Some are not `200`: transmission returns `409`, sillytavern `401`. Keep `== 200` plus `[RESPONSE_TIME] < 1000` only for genuinely slow endpoints.
- The `url`, `group`, and `name` together fix the Gatus key for the rest of the pipeline.

2. **Kromgo** — `charts/fiorali/kromgo-configmap.yaml`, add two metrics keyed on the Gatus key (this repo uses `[24h]` windows, not 30d):
```yaml
- name: <service>_uptime
  query: round(sum(increase(gatus_results_total{key="<key>", success="true"}[24h])) / sum(increase(gatus_results_total{key="<key>"}[24h])) * 100, 1)
  suffix: "%"
  colors: [{color: "green", min: 99, max: 100}, {color: "orange", min: 95, max: 98.99}, {color: "red", min: 0, max: 94.99}]
- name: <gatus_key>
  query: round(avg_over_time(gatus_results_duration_seconds{key="<key>"}[24h]) * 1000, 1)
  suffix: "ms"
  colors: [{color: "green", min: 0, max: 150}, {color: "orange", min: 151, max: 400}, {color: "red", min: 401, max: 999999}]
```
- The response-time metric **name must equal the Gatus key** — the README badge and SVG filename derive from it.
- Fast endpoints (static UI, e.g. plex, tautulli, tdarr): the 0–150ms thresholds above. Slower API endpoints (radarr, sonarr, prowlarr): use 0–500 / 501–999 / 1000+.

3. **git-sync** — `charts/fiorali/git-sync.yaml`, add both metric names to the `KROMGO_QUERIES` env (comma-separated), next to siblings:
- `<service>_uptime` → `<service>_uptime.json` (Up badge)
- `<gatus_key>` → `<gatus_key>.json` (Latency badge) **and** `badges/<gatus_key>-chart.svg` (the 24h chart the badge links to)

4. **README.md** — add a row to the service's category table (Media Management, Kubernetes Core, Monitoring, Home Security, Other, External) and two badges:
```
![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/<service>_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/<gatus_key>.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/<gatus_key>-chart.svg)
```
- The Metrics column is width-padded to align the table. Measure a neighbor **data** row and rebuild the row programmatically (do not hand-space):
```sh
# Column widths of a reference data row in the same table (line number varies):
awk 'NR==<row>{n=split($0,a,"|"); for(i=1;i<=n;i++) print i, length(a[i])}' README.md
```
```python
lines = open("README.md", encoding="utf-8").read().splitlines()
ref = next(l for l in lines if "[<neighbor>]" in l)   # any data row in the same table
c = ref.split("|")
badge = "<the badge string above>"
print("|" + f"[<service>](https://github.com/...)".ljust(len(c[1])) + "|" +
      c[2].ljust(len(c[2])) + "|" + badge.ljust(len(c[3])) + "|" +
      " Purpose text".ljust(len(c[4])) + "|")
```
- Reusing the neighbor's criticality column (`c[2]`) verbatim preserves the `●○` glyphs. Pick a data row, not the header (the header's criticality column is narrower).
- If the service has a web portal, also add it (alphabetically) to the Handy Links list: `- [name](http://<service>.fiora.li)`.
- Badge host `https://jaredfiorali.github.io/infrastructure/` is the GitHub Pages site for the `gh-pages` branch. Change it only if the repo/host moves.

**Timing:** badges stay "unknown" until deploy + the git-sync cron (~23:05 UTC daily) runs. Gatus must come up first so the Gatus key exists; until it does, Kromgo's query and git-sync's fetch return empty for that service.

### 8. Bump Chart Version

Edit `~/Documents/infrastructure/charts/fiorali/Chart.yaml` and increment the version:

```yaml
version: 0.2.171  # increment from current
```

### 9. Commit and Push

```bash
cd ~/Documents/infrastructure
git add charts/fiorali/<service>.yaml applications/<service>.yaml \
  charts/fiorali/Chart.yaml \
  charts/fiorali/gatus-configmap.yaml charts/fiorali/kromgo-configmap.yaml \
  charts/fiorali/git-sync.yaml README.md
git commit -m "Add <service> to fleet"
git push origin main
```

### 10. Monitor Deployment

- GitHub Actions will trigger `helm package` and publish to GitHub Pages
- ArgoCD will sync the new chart version
- Check ArgoCD dashboard or use `kubectl get application <service> -n argocd`
- Monitor logs with `kubectl logs <pod-name> -n <namespace>` or Grafana

### 11. Review Popeye Score (post-deploy hygiene gate)

Popeye scans **every** resource cluster-wide every 10 min (`*/10 * * * *`) and flags issues. A new service will trigger some codes — either a real problem to fix or a false positive to whitelist. This is the one place to catch them before they sink the cluster's score (there's a `PopeyeLowScore` alert for score < 100). Unlike step 7, this is a *review* step, not a config-file addition.

**Run the scan** (the `popeye` deployment is disabled; each run is a one-shot cronjob pod — read the newest one's logs):
```bash
K=/Users/jared/Documents/infrastructure/kubeconfig   # absolute path required; ~ fails
KUB=/opt/homebrew/bin/kubectl
POD=$($KUB get pods -n popeye --kubeconfig="$K" --no-headers | awk '{print $1}' | sort | tail -1)
$KUB logs "$POD" -n popeye --kubeconfig="$K" > /tmp/popeye.json
```
The report is JSON; findings live in `sections[].issues`, keyed by `namespace/name`, each message tagged `[POP-xxx]`. Filter to your service:
```python
import json
d = json.load(open("/tmp/popeye.json"))
for s in d["popeye"]["sections"]:
    for key, lst in (s.get("issues") or {}).items():
        if key.startswith("<service>/"):
            for it in (lst if isinstance(lst, list) else [lst]):
                print(it.get("message", ""))
```

**Decide fix vs. whitelist** — fix real issues, whitelist only genuine false positives:

| Codes | Meaning | Fix it by… |
|-------|---------|-----------|
| 1200 / 1206 / 1207 | NetworkPolicy won't match pods (often a hostNetwork false positive) | Add/repair the NetworkPolicy; whitelist only if hostNetwork makes the IPBlock legitimately unmatched |
| 503 / 109 | CPU/memory under-allocated vs real load | Raise `resources.requests` to match observed usage |
| 101 | Image tagged `latest` | Pin to a version tag or `@sha256:` digest |
| 302 / 306 | Pod/container runs as root | Set a non-root `runAsUser` unless the image must bootstrap as root |
| 1103 / 1107 | LoadBalancer "could be expensive" | Use ClusterIP + ingress unless a public LB is genuinely required |

**Whitelist false positives** — add an `excludes` entry in `charts/fiorali/popeye.yaml` (the embedded `spinach.yaml`), keyed on the service's real `app:` label:
```yaml
excludes:
  labels:
    - labels:
        app: [<service>, <existing siblings...>]
      codes: [1206, 302, 306, 1103]   # only the codes your service actually triggered
```
- Confirm the label first: `kubectl get <res> -n <service> --kubeconfig="$K" -o jsonpath='{.metadata.labels}'`. The exclude matches on this label.
- Existing patterns to mirror: 1206 for hostNetwork netpols, 302/306 for intentional-root images, 1103/1107 for LB services.

**Deploy the whitelist** — it lives in `popeye.yaml`, so it needs its **own chart bump**, almost always a *second* bump after the service deploy (you can't know the codes until the service is live):
```bash
./other/scripts/hw-manage/chart-bump.sh --message "Whitelist <service> in popeye scan"
git push origin main
```
ArgoCD redeploys popeye; the next cron run picks up the new excludes. Re-run the scan and confirm your service no longer lists the whitelisted codes. If a code is a real issue (not a false positive), fix the manifest and redeploy the service instead — do not whitelist it.

**Timing:** scans run every 10 min; the whitelist takes effect on the first run after ArgoCD redeploys popeye.

## Troubleshooting

- **Service not appearing:** Check that the override file is valid YAML and properly named
- **Secrets not loading:** Verify External Secrets Operator is running and params exist in Parameter Store
- **No web access:** Confirm ingress host resolves through Cloudflare/Zero Trust
- **Longhorn volume issues:** Ensure storage class `longhorn` is available and healthy
- **High resource usage:** Check `kubectl top pods --namespace=<namespace>` for CPU/memory

## Reference Services

- For media apps (sonarr/radarr): Look at `sonarr.yaml`, `radarr.yaml`
- For monitoring: Look at `grafana.yaml`, `prometheus.yaml`
- For proxy/ingress: Look at `cloudflared.yaml`
- For databases: Look at `influxdb.yaml`, `postgres.yaml`
- For home automation: Look at `home-assistant.yaml`, `scrypted.yaml`