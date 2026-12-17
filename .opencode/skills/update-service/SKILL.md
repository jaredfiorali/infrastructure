---
name: Update Service
description: Update an existing service's image tag, version, or configuration in the homelab.
tags: [infrastructure, homelab, helm, update]
---

## Overview

Services are updated by editing their override file (`charts/fiorali/<service>.yaml`) and bumping the Chart version. The image tag update triggers ArgoCD to redeploy.

## Manual Update

1. Edit the service's override file:
   ```bash
   cd ~/Documents/infrastructure
   # Edit image tag, version, or configuration
   vim charts/fiorali/<service>.yaml
   ```

2. Bump Chart version:
   ```bash
   # Edit Chart.yaml version field
   vim charts/fiorali/Chart.yaml
   ```

3. Commit and push:
   ```bash
   git add charts/fiorali/<service>.yaml charts/fiorali/Chart.yaml
   git commit -m "Update <service> to <new_version>"
   git push origin main
   ```

4. ArgoCD syncs and the service updates.

## Popeye Review (post-update check)

Any change can introduce popeye findings — a new `latest` tag (POP-101), a root security context (POP-302/306), or altered resources (POP-503/109). After ArgoCD redeploys, verify your change didn't lower the cluster score. The scan is identical to the `add-service` workflow:
```bash
K=/Users/jared/Documents/infrastructure/kubeconfig   # absolute path required; ~ fails
KUB=/opt/homebrew/bin/kubectl
POD=$($KUB get pods -n popeye --kubeconfig="$K" --no-headers | awk '{print $1}' | sort | tail -1)
$KUB logs "$POD" -n popeye --kubeconfig="$K" > /tmp/popeye.json
```
Then filter for your service and decide fix vs. whitelist — see **Step 11 in `add-service`** for the JSON parser and the fix-vs-whitelist table.

- **Real issue from your change** (e.g. you tagged `latest`, or dropped a non-root user): fix the manifest and redeploy — do not whitelist.
- **Pre-existing false positive your change didn't touch**: already whitelisted; nothing to do.
- **New legitimate false positive** (e.g. you added a hostNetwork pod): add an `excludes` entry to `charts/fiorali/popeye.yaml` and bump the chart (a separate second bump, as in `add-service`).

## Automated Updates (argocd-image-updater)

The cluster runs argocd-image-updater which scans for image updates. For most services, this handles updates automatically without manual intervention.

**Note:** Longhorn is updated manually and is not auto-synced due to its criticality.

## Rollback

To roll back a service update:
```bash
# Revert the override file and Chart version
git revert <commit_hash>
git push origin main
```