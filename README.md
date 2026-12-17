# Fiorali Infrastructure Operations Repository

Kubernetes cluster managed with ArgoCD and GitHub Actions, using Longhorn for persistent storage

[![k3s](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/kubernetes_version.json&style=for-the-badge&logo=kubernetes&logoColor=white&labelColor=blue&color=green&label=k3s)](https://k3s.io)
[![DietPi](https://img.shields.io/endpoint?url=https%3A%2F%2Fjaredfiorali.github.io%2Finfrastructure%2Fdietpi_version.json&style=for-the-badge&logo=raspberrypi&logoColor=white&labelColor=blue&color=green&label=dietpi)](https://dietpi.com)
[![ArgoCD](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/argocd_version.json&style=for-the-badge&logo=argo&logoColor=white&labelColor=blue&color=green&label=argocd)](https://argo-cd.readthedocs.io/en/stable)

![Cluster Uptime](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_uptime_days.json&style=flat-square&label=Uptime)
![Nodes](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_node_count.json&style=flat-square&label=Nodes)
![Pods](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_pod_count.json&style=flat-square&label=Pods)
![CPU](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_cpu_usage.json&style=flat-square&label=CPU)
![Memory](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_memory_usage.json&style=flat-square&label=Memory)
![Power](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_power_usage.json&style=flat-square&label=Power)
![Popeye](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/cluster_popeye_score.json&style=flat-square&label=Popeye)

This is my attempt to formalize and document my homelab, partly for myself, and partly so there's some documentation if I get hit by a bus 🚌

It's basically a mono repo for my home infrastructure and Kubernetes cluster. My aim is to follow Infrastructure as Code (IaC) principals and GitOps practices using tools like [ArgoCD](https://argo-cd.readthedocs.io/en/stable), [Kubernetes](https://kubernetes.io), and [GitHub Actions](https://github.com/features/actions).

<a href="https://www.buymeacoffee.com/jaredfiorali" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/default-orange.png" alt="Buy Me A Coffee" height="41" width="174"></a>

## Kubernetes

The Kubernetes cluster is running across 10 Raspberry Pi's, where 5 of the nodes are Raspberry Pi 4's (worker nodes), and the other 5 are Raspberry Pi 5's (master nodes). Node names are denoted with a numeric suffix, depending on their physical placement in the server room.

| Hardware Model  | Node Name   | Role   | Storage   |
|-----------------|-------------|--------|-----------|
| Raspberry Pi 4  | rpi4-node-x | worker | 500GB USB |
| Raspberry Pi 5  | rpi5-node-x | master | 2TB SSD   |

In a typical setup, workloads are only provisioned on worker nodes. However given the compute requirements for the entire cluster, workloads are provisioned across all nodes. In essence the only discernable difference between master and worker nodes is that `kubectl` commands can be run against the master nodes.

### Storage

Storage is handled by [Longhorn](https://longhorn.io). Storage is split between node types (you can reference the [Kubernetes hardware for details](#kubernetes)).

Given the speed difference between the two disk types (SSD vs USB), slower long term volumes are provisioned on the USB drives while the volumes that require speed are stored on the SSD's. The majority of volumes are configured with 2 replicas in the event a single node goes down.

A small subset (~5G) of "critical" data is [sent to an Amazon S3 bucket](https://ca-central-1.console.aws.amazon.com/console/home), in order to ensure that data will be secure in the event of an unrecoverable error in the cluster. Data being backed up includes (but is not limited to): dawarich, home-assistant, influxdb.

There are a few applications that only need a postgres database to run (sonarr, prowlarr, radarr, etc). These dependant applications can be viewed in the [dependency diagram](#application-dependency-diagram) below. These have been configured to use [supabase](https://supabase.com) to host their required postgres databases. This lightens the storage/maintenance requirements for Longhorn.

### Secrets Management

Secrets for various Kubernetes applications are stored in the [AWS Parameter Store](https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html). This allows for secrets to be kept externally in a secure location, allowing for easy recovery in the event that the cluster needs to be rebuilt from a catastrophic error.

### Applications

Each application is defined in the [charts/fiorali](./charts/fiorali) directory. Below you will find a quick explainer on each application. The response time badges link to an hourly breakdown of the response time's for each service.

#### Media Management

| Application                                                   | Critical? | Metrics                                                                                                                                                                                                                                                                                                                                                                                                                                       | Purpose                                                                  |
|---------------------------------------------------------------|-----------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------------|
| [kometa](https://github.com/Kometa-Team/Kometa)               | ●○○       | ![Last&nbsp;Run](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/kometa_uptime.json&style=flat-square&label=Last&nbsp;Run&nbsp;30d)&nbsp;                                                                                                                                                                                                                                                                   | Scans IMDB and other sites to auto-downloads them                        |
| [tdarr](https://tdarr.app)                                    | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/tdarr_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_tdarr.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_tdarr-chart.svg)                      | Transcodes and optimizes media files for the library                     |
| [plex](https://www.plex.tv)                                   | ●●○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/plex_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_plex.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_plex-chart.svg)                         | Serves local media (Movies, TV, Workout Videos, etc)                     |
| [prowlarr](https://prowlarr.com)                              | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/prowlarr_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_prowlarr.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_prowlarr-chart.svg)             | Supplements radarr/sonarr with additional indexers                       |
| [flaresolverr](https://github.com/FlareSolverr/FlareSolverr)  | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/flaresolverr_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_flaresolverr.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_flaresolverr-chart.svg) | Proxies requests for prowlarr to successfully pass Cloudflare challenges |
| [radarr](https://radarr.video)                                | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/radarr_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_radarr.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_radarr-chart.svg)                   | Movie indexer                                                            |
| [sonarr](https://sonarr.tv)                                   | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/sonarr_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_sonarr.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_sonarr-chart.svg)                   | TV Show indexer                                                          |
| [tautulli](https://tautulli.com)                              | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/tautulli_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_tautulli.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_tautulli-chart.svg)             | Keeps track of various statistics for Plex                               |
| [transmission](https://transmissionbt.com)                    | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/transmission_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_transmission.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_transmission-chart.svg) | Torrent downloader                                                       |
| [metube](https://github.com/alexta69/metube)                  | ●○○       |![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/metube_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_metube.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_metube-chart.svg)                    | One-off YouTube downloader                                               |
| [gluetun](https://github.com/qdm12/gluetun)                   | ●○○       | | VPN sidecar for transmission                                             |

#### Kubernetes Core

| Application                                                         | Critical? | Metrics                                                                                                                                                                                                                                                                                                                                                                                                                         | Purpose                                                        |
|---------------------------------------------------------------------|-----------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------------------------------------------------------------|
| [argocd](https://argo-cd.readthedocs.io)                            | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/argocd_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/kubernetes-core_argo.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/kubernetes-core_argo-chart.svg)           | Deploys changes to this repo to the cluster                    |
| [argocd-image-updater](https://argocd-image-updater.readthedocs.io) | ●○○       | | Scans remote docker images and syncs repo if there are updates |
| [external-secrets](https://external-secrets.io)                     | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/external-secrets_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/kubernetes-core_external-secrets.json&style=flat-square&label=Latency&nbsp;24h)                                                                            | Pulls secrets from external providers into the cluster         |
| [longhorn](https://longhorn.io)                                     | ●●●       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/longhorn_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/kubernetes-core_longhorn.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/kubernetes-core_longhorn-chart.svg) | Provisions persistent storage for Applications                 |
| [metallb](https://metallb.io)                                       | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/metallb_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;                                                                                                                                                                                                                                                                          | Creates Virtual IP addresses for Load Balancing traffic.       |

#### Monitoring

| Application                                        | Critical? | Metrics                                                                                                                                                                                                                                                                                                                                                                                                                     | Purpose                                                            |
|----------------------------------------------------|-----------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------|
| [alloy](https://grafana.com/docs/alloy)            | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/alloy_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/monitoring_alloy.json&style=flat-square&label=Latency&nbsp;24h)                                                                                                   | Scans pod logs and saves them to loki                              |
| git-sync                                           | ●○○       | ![Last&nbsp;Run](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/git-sync_uptime.json&style=flat-square&label=Last&nbsp;Run&nbsp;30d)&nbsp;                                                                                                                                                                                                                                               | Custom script to read kromgo endpoints and save metrics to git     |
| [grafana](https://grafana.com/docs/grafana/latest) | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/grafana_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/monitoring_grafana-oss.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/monitoring_grafana-oss-chart.svg)  | Create and display various dashboards for monitoring the cluster   |
| [kromgo](https://github.com/kashalls/kromgo)       | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/kromgo_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/monitoring_kromgo.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/monitoring_kromgo-chart.svg)             | Easily surfaces and formats pre-defined prometheus queries         |
| [loki](https://grafana.com/docs/loki)              | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/loki_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/monitoring_loki.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/monitoring_loki-chart.svg)                   | Aggregates alloy output and log query tool                         |
| [prometheus](https://prometheus.io)                | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/prometheus_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/monitoring_prometheus.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/monitoring_prometheus-chart.svg) | Queryable bucket for cluster metrics                               |
| [popeye](https://popeyecli.io)                     | ●○○       | ![Last&nbsp;Run](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/popeye_uptime.json&style=flat-square&label=Last&nbsp;Run&nbsp;30d)&nbsp;                                                                                                                                                                                                                                                 | "linter" for the cluster                                           |
| reflection-insights                     | ●○○       | ![Last&nbsp;Run](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/reflection_insights_uptime.json&style=flat-square&label=Last&nbsp;Run&nbsp;30d)&nbsp;   | Daily self-reflection trend + correlation report (Jared)   |
| [unifi-poller](https://unpoller.com)               | ●○○       | ![Scrape&nbsp;Failures](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/unpoller_uptime.json&style=flat-square&label=Scrape&nbsp;Failures&nbsp;30d)&nbsp;                                                                                                                                                                                                                                 | Scans the Unifi network equipment and stores metrics in prometheus |

#### Home Security

| Application                                     | Critical? | Metrics                                                                                                                                                                                                                                                                                                                                                                                                                                       | Purpose                                                             |
|-------------------------------------------------|-----------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------------------------------------------|
| [scrypted](https://www.scrypted.app)            | ●●○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/scrypted_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/home-security_scrypted.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/home-security_scrypted-chart.svg)                   | Reads Unifi camera feed and exposes it to HomeKit                   |
| [home-assistant](https://www.home-assistant.io) | ●●○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/home_assistant_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/home-security_home-assistant.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/home-security_home-assistant-chart.svg) | Allows for complex automation to be written for various IoT devices |

#### Other

| Application                                               | Critical? | Metrics                                                                                                                                                                                                                                                                                                                                                                                                              | Purpose                                                          |
|-----------------------------------------------------------|-----------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|------------------------------------------------------------------|
| [dawarich-app](https://github.com/Freika/dawarich)        | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/dawarich_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/other_dawarich.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/other_dawarich-chart.svg)          | Stores ingested location data (from HA) and displays it on a map |
| [romm](https://github.com/rommapp/romm)                   | ●○○                                                                                                                                                                                                                                                                                                                                                                                                                  |![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/romm_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/media-management_romm.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/media-management_romm-chart.svg)| Game ROM manager|
| [influxdb](https://www.influxdata.com/products/influxdb)  | ●●●       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/influxdb_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/other_influxdb.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/other_influxdb-chart.svg)          | Stores data for the "reflection" app                             |
| [linkding](https://github.com/sissbruecker/linkding)      | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/linkding_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/other_linkding.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/other_linkding-chart.svg)          | Bookmark manager                                                 |
| [sillytavern](https://github.com/SillyTavern/SillyTavern) | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/sillytavern_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/other_sillytavern.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/other_sillytavern-chart.svg) | LLM chat frontend                                                |
| [speedtest](https://openspeedtest.com)                    | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/speedtest_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/other_speedtest.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/other_speedtest-chart.svg)       | Local speedtest server to check internal network speeds          |
|[unifi-toolkit](https://github.com/Crostalk-Solutions/unifi-toolkit)|●○○        |![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/unifi-toolkit_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/other_unifi-toolkit.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/other_unifi-toolkit-chart.svg)|Web UI for UniFi OS controllers (Wi-Fi Stalker, Threat Watch, Network Pulse)|
| [keystone](https://github.com/seeARMS/keystone)           | ●○○       | ![Up](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/infrastructure_keystone_uptime.json&style=flat-square&label=Up&nbsp;24h)&nbsp;[![Latency&nbsp;24h](https://img.shields.io/endpoint?url=https://jaredfiorali.github.io/infrastructure/infrastructure_keystone.json&style=flat-square&label=Latency&nbsp;24h)](https://jaredfiorali.github.io/infrastructure/badges/infrastructure_keystone-chart.svg)  | AI Key for UniFi Protect: Find Anything, faces, LPR              |

#### External

| Application                                                                                                              | Critical? | Purpose                                |
|--------------------------------------------------------------------------------------------------------------------------|-----------|----------------------------------------|
| [supabase](https://supabase.com)                                                                                         | ●○○       | Externally hosted postgres DB.         |
| [cloudflare](https://cloudflare.com)                                                                                     | ●○○       | DNS provider for cloudflared service   |
| [AWS Parameter Store](https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html) | ●○○       | Secrets manager for Kubernetes secrets |

#### Application Dependency Diagram

```mermaid
graph LR
    subgraph "External Services"
        X[cloudflare]:::purple
        Y[supabase]:::purple
    end

    subgraph "Monitoring & Core Services"
        L[grafana]:::blue
        Z[git-sync]:::blue
        N[kromgo]:::blue
        I[prometheus]:::blue
        O[loki]:::blue
        K[alloy]:::blue
        Q[gatus]:::blue
    end

    subgraph "Media Management"
        C[radarr]:::red
        D[sonarr]:::red
        B[prowlarr]:::red
        P[flaresolverr]:::red
        F[transmission]:::red
        G[gluetun]:::red
        A[plex]:::red
        E[tautulli]:::red
    end

    subgraph "Home & Personal"
        T[dawarich<br>#91;app/sidekiq/redis#93;]:::orange
        S[home-assistant]:::green
        R[scrypted]:::green
        V[linkding]:::orange
        M[influxdb]:::orange
    end

    subgraph "Infrastructure"
        J[longhorn]:::pink
        H[replicated volumes]:::pink
    end

    %% External dependencies
    W -.-> X
    L -.-> Y
    B -.-> Y
    C -.-> Y
    D -.-> Y
    V -.-> Y
    T -.-> Y
    Q -.-> Y

    %% Monitoring flow
    Z --> N
    N --> I
    O --> K

    %% Media management flow
    P --> B
    B --> C
    C --> F
    B --> D
    D --> F
    F --> G
    E --> A

    %% Dawarich dependencies
    T --> S

    %% Storage dependencies
    A --> H
    E --> H
    S --> H
    M --> H
    R --> H

    %% Infrastructure provisioning
    J --> |provisions| H

classDef red stroke:#f00
classDef blue stroke:#00f
classDef green stroke:#0f0
classDef orange stroke:#f96
classDef pink stroke:#f9f
classDef purple stroke:#a5f
```

### Deployment workflow

#### Codebase (ArgoCD File-Based & Helm)

Applications are deployed using ArgoCD's [file-based manifest](https://argo-cd.readthedocs.io/en/stable/user-guide/multiple_sources/#file-based) and [app-of-apps](https://argo-cd.readthedocs.io/en/stable/operator-manual/cluster-bootstrapping/) patterns. The `applications/app-of-apps.yaml` acts as the central coordinator, watching all `.yaml` files in the `applications/` directory and deploying each as an individual ArgoCD Application resource. Each application manifest can optionally compose multiple Helm charts (typically a community chart plus a custom `fiorali` chart with per-service overrides).

Individual helm charts in `charts/fiorali/` are also compiled and published for flexibility, allowing changes to be managed at either the chart level or the manifest level.

#### Compiling Charts (Github Action)

When code is pushed to the `main` branch, it triggers a [Github action](https://github.com/jaredfiorali/infrastructure/actions) which [compiles and packages](https://github.com/jaredfiorali/infrastructure/releases) the helm charts into actual kubernetes yaml files that can be used in deployments, and then publishes them via [github pages](https://github.com/jaredfiorali/infrastructure/deployments/github-pages).

#### CD Pipeline (ArgoCD)

[ArgoCD](https://argo-cd.readthedocs.io) is the deployment automation tool that I use to keep each defined application in sync with the code defined in this repo. ArgoCD will watch for any code changes, and if any changes are discovered, it will auto-sync the updated application code with the cluster.

All 34+ services are configured with auto-sync, auto-prune, and self-heal. Longhorn is the notable exception — its auto-sync is disabled given how critical it is for storage.

#### Updates (argocd-image-updater)

The last piece of this system is the [argocd-image-updater](https://argocd-image-updater.readthedocs.io). Within each application is a definition to scan a specific docker image, and if an update is found, then the argocd-image-updater will update the code repo with the updated image.

In order to apply the updated image to the cluster, an update to the [Chart.yaml](./charts/fiorali/Chart.yaml) file will need to be done, as ArgoCD will only deploy when there's a chart version update, not a repo commit. This is helpful, as it means updates are as frequent as I want them to be.

#### Deployment Diagram

```mermaid
graph TD
    subgraph "Development"
        A[User/Developer]:::user
    end

    subgraph "Source Control"
        B[GitHub Repo<br>infrastructure]:::repo
    end

    subgraph "CI/CD Pipeline"
        F[GitHub Actions<br>Build & Package]:::ci
        C[GitHub Pages<br>Helm Charts]:::registry
    end

    subgraph "GitOps Automation"
        G[ArgoCD<br>Image Updater]:::automation
        D[ArgoCD<br>Controller]:::automation
    end

    subgraph "Infrastructure"
        E[Kubernetes Cluster<br>10x Raspberry Pi]:::cluster
    end

    %% Development flow
    A -->|git push| B

    %% CI/CD Pipeline
    B -->|triggers| F
    F -->|publishes| C

    %% GitOps automation
    B -.->|watches| G
    G -->|updates images| B
    D -->|reads charts| C
    D -->|deploys| E

    %% Manual trigger path
    B -.->|chart version bump| F

classDef user stroke:#1565c0
classDef repo stroke:#6a1b9a
classDef ci stroke:#2e30d32
classDef registry stroke:#ef6c00
classDef automation stroke:#c2185b
classDef cluster stroke:#d32f2f
```

## Repo Directories

This Git repository contains the following directories for the [Kubernetes](./charts/fiorali) deployments.

```sh
📁 charts
├── 📁 fiorali        # application value definitions
   ├── 📄 Chart.yaml  # sets the version of the compiled helm charts
   ├── 📁 templates   # helm charts use to populate values
   ├── 📁 other       # various non-helm utilities
       ├── 📁 configs     # anything that might be used for external configs
       ├── 📁 scripts     # various helper scripts
```

## Network

The network infrastructure consists largely of [Unifi hardware](#hardware), which is managed through the [Unifi App portal](https://unifi.ui.com).

### Network Diagram

```mermaid
graph TD
    subgraph "ISP & Gateways"
        A[Modem]:::isp
        B[UDM SE<br>Backup]:::gateway
        C[UDM SE<br>Primary/NVR]:::gateway
    end

    subgraph "Core Network"
        D[USW Pro Max 24 PoE<br>Main Switch]:::switch
    end

    subgraph "Family & Dining Areas"
        E[U7 Pro XG<br>Family Room]:::wifi
        F[U7 Pro XG<br>Dining Room]:::wifi
    end

    subgraph "Theatre Setup"
        G[USW Ultra<br>Theatre-1]:::switch
        H[U6 Mesh<br>Theatre]:::wifi
        O[USW Ultra<br>Theatre-2]:::switch
    end

    subgraph "Security System"
        I[G4 Dome<br>East Camera]:::camera
        J[UP FloodLight<br>East]:::security
        M[G5 PTZ<br>Driveway]:::camera
        N[UP FloodLight<br>West]:::security
        P[UP Siren<br>Garage]:::security
    end

    subgraph "Office & Garage"
        K[USW Flex 2.5G<br>Garage Switch]:::switch
        L[U7 Pro XG<br>Office]:::wifi
    end

    %% ISP connections
    A --> B
    A --> C

    %% Gateway to main switch
    B --> D
    C --> D

    %% Main switch to areas
    D --> E
    D --> F
    D --> G
    D --> I
    D --> J
    D --> K

    %% Theatre connections
    G --> H
    G --> O

    %% Garage switch connections
    K --> L
    K --> M
    K --> N
    K --> P

classDef isp stroke:#01579b
classDef gateway stroke:#4a148c
classDef switch stroke:#1b5e20
classDef wifi stroke:#e65100
classDef camera stroke:#c62828
classDef security stroke:#ad1457
```

### VLANs

#### Purpose

The devices on the network are divided by VLANs, each with their own purpose. Below is a quick breakdown of each VLAN and it's designated purpose:

| VLAN Name         | VLAN ID | IP Range     | Purpose                                                          |
|-------------------|---------|--------------|------------------------------------------------------------------|
| VPN               | 3       | 192.168.3.x  | For devices which connect via VPN                                |
| Guest             | 5       | 192.168.5.x  | Untrusted devices from visitors.                                 |
| IoT (No Internet) | 8       | 192.168.8.x  | IoT devices that do not need the internet to function            |
| IoT (Isolated)    | 9       | 192.168.9.x  | IoT devices that only need the internet to function              |
| IoT               | 10      | 192.168.10.x | IoT devices that need the internet and local network to function |
| Secure Devices    | 15      | 192.168.15.x | Personal devices that are trusted with security updates          |
| Servers           | 20      | 192.168.20.x | Computers running in the Kubernetes cluster                      |
| Network Gear      | 24      | 192.168.24.x | VLAN management  network                                         |

#### VLAN Diagram

```mermaid
graph TD
    %% Untrusted VLANs
    subgraph "Untrusted"
        D[IoT - Isolated<br>192.168.9.x]:::iot
        C[IoT - No Internet<br>192.168.8.x]:::iot
        E[IoT<br>192.168.10.x]:::iot
        B[Guest<br>192.168.5.x]:::guest
    end

    %% Trusted VLANs
    subgraph "Trusted"
        A[VPN<br>192.168.3.x]:::secure_devices
        F[Secure Devices<br>192.168.15.x]:::secure_devices
        G[Servers<br>192.168.20.x]:::trusted
        H[Core Network<br>192.168.24.x]:::trusted
    end

    %% Allowed communication paths
    A <--> F
    F <--> G
    G <--> H
    F <--> H
    A <--> E
    F <--> E
    C --> E
    E --> C
    B -.->|Isolated| B
    D -.->|Isolated| D

classDef iot stroke:#d32f2f
classDef guest stroke:#ef6c00
classDef secure_devices stroke:#2e30d32
classDef trusted stroke:#6a1b9a
```

### DNS

There is a network wide configuration which forces all traffic on port 53 to route to a specific CloudFlare endpoint. This endpoint was configured in using [CloudFlare's Zero Trust feature](https://one.dash.cloudflare.com), and essentially acts as an ad blocker across the network. By default all traffic is filtered using [CloudFlare's CIPA Filter](https://developers.cloudflare.com/learning-paths/cybersafe/concepts/cipa-overview/). A subset of traffic is [routed via the cloudflared service](#other) in the cluster, which circumvents the CIPA filter.

[There is a GitHub Action in this repo](https://github.com/jaredfiorali/Cloudflare-Gateway-Pihole) which runs every so often and updates the block list on CloudFlare's end. In rare cases the block list will incidentally block legitimate applications, which will need to be added to the Allow List.

#### DNS Diagram

```mermaid
graph TD
    subgraph "CIPA Filtered VLANs"
        B[Guest<br>192.168.5.x]:::vlan_cipa
        D[IoT - Isolated<br>192.168.9.x]:::vlan_cipa
        E[IoT<br>192.168.10.x]:::vlan_cipa
    end

    subgraph "Ad Block Filtered VLANs"
        A[VPN<br>192.168.3.x]:::vlan_adblock
        F[Secure Devices<br>192.168.15.x]:::vlan_adblock
    end

    subgraph "Unfiltered VLANs"
        G[Servers<br>192.168.20.x]:::vlan_unfiltered
        H[Core Network<br>192.168.24.x]:::vlan_unfiltered
    end

    subgraph "Isolated/No Internet"
        C[IoT - No Internet<br>192.168.8.x]:::vlan_isolated
    end

    subgraph "Kubernetes Cluster"
        M[cloudflared pods]:::k8s_cluster
    end

    subgraph "CloudFlare DNS Processing Chain"
        I[CIPA Filter<br>Family Safety]:::external_service
        J[Custom Ad Block<br>Pi-hole Lists]:::external_service
        K[Standard DNS<br>1.1.1.1]:::external_service
        L((Internet)):::external_service
    end


    %% VLAN routing to appropriate filtering level
    B --> I
    D --> I
    E --> I

    A --> M
    F --> M

    M --> J

    G --> K
    H --> K

    %% Filter processing chain
    I --> J
    J --> K
    K --> L

    %% No internet access
    C -.->|No DNS/Internet| C

classDef vlan_cipa stroke:#d32f2f
classDef vlan_adblock stroke:#ef6c00
classDef vlan_unfiltered stroke:#2e30d32
classDef vlan_isolated stroke:#6a1b9a
classDef k8s_cluster stroke:#1565c0
classDef external_service stroke:#c2185b
```

### Ingress TLS & ACME (Traefik)

All `*.fiora.li` HTTPS is served by the k3s-bundled [Traefik](https://traefik.io) load balancer from a wildcard Let's Encrypt certificate obtained via the **DNS-01 challenge**. Port 80 is blocked externally, so HTTP-01 is not an option, and cert-manager is not used — Traefik's native ACME client (lego) handles it.

| | |
|---|---|
| Certificate | `fiora.li` + `*.fiora.li` (wildcard), served to every ingress by the default TLS store via SNI |
| DNS-01 provider | Cloudflare (DNS-only / proxied); `*.fiora.li` → Traefik LoadBalancer VIP `192.168.21.20` |
| Credential | Cloudflare API token in secret `traefik-cloudflare-token` (`kube-system`) |
| Replica count | **1** — the ACME/lego flow does not support more than 1 replica |

The current configuration is kept as cluster state via a `HelmChartConfig` and is saved for rebuilds at [`charts/traefik-helmchartconfig.yaml`](charts/traefik-helmchartconfig.yaml) (apply with `kubectl apply -f charts/traefik-helmchartconfig.yaml`). Nothing here is committed to the repo; the API token lives only in the cluster secret.

#### The DNS intercept gotcha

This network forces **all** DNS (port 53) to a Cloudflare Zero Trust recursive resolver — including queries aimed directly at the authoritative nameservers (`bill`/`cruz.ns.cloudflare.com`) and public resolvers (`1.1.1.1`, `8.8.8.8`). See [DNS](#dns).

lego verifies a DNS-01 challenge by querying the zone's authoritative nameserver with recursion-desired `RD=0`. The intercept redirects that query to a *recursive* resolver, which returns an empty `NOERROR` (it is not authoritative), so lego's local propagation check never sees the record it just published — even though the record is live and Let's Encrypt validates it correctly against Cloudflare's real authoritative servers.

The fix is to **disable lego's local propagation check** and let Let's Encrypt validate directly:

```yaml
certificatesResolvers:
  letsencrypt:
    acme:
      dnsChallenge:
        provider: cloudflare
        resolvers: ["1.1.1.1:53"]
        propagation:
          disableChecks: true     # skip the intercept-broken local pre-check
          delayBeforeChecks: 60s    # safety margin before notifying ACME
```

(`disableChecks` + `delayBeforeChecks` are Traefik v3 field names; on Traefik v2 they are `disablePropagationCheck: true` and `delayBeforeCheck`.)

Two other cluster-specific settings in the same `HelmChartConfig`:
- `deployment.hostAliases` maps the `bill`/`cruz` Cloudflare nameservers to their IPv4 addresses. This cluster has no IPv6 route and CoreDNS hands out IPv6 for the NS names, which makes IPv6-first lego fail to reach them.
- `acme.storage` is an `emptyDir`, not a PVC (Longhorn could not mount the PVC on all nodes).

#### Creating the API-token secret (rebuild)

The token is never stored in the repo. Create the secret from your own environment variable:

```bash
export CF_DNS_API_TOKEN='cfut_your-token-here'   # your Cloudflare API token
kubectl create secret generic traefik-cloudflare-token -n kube-system \
  --from-literal=token="$CF_DNS_API_TOKEN"
```

#### Staging first, then production

Always issue against Let's Encrypt **staging** first, verify, then flip to production by changing only `caServer`:

```diff
- caServer: https://acme-staging-v02.api.letsencrypt.org/directory
+ caServer: https://acme-v02.api.letsencrypt.org/directory
```

Because `acme.json` is an `emptyDir`, the resulting rollout gives lego a fresh ACME account and it re-issues the wildcard from production. Verify the served certificate:

```bash
kubectl get helmchartconfig traefik -n kube-system -o yaml | grep caServer
echo | openssl s_client -connect 192.168.21.20:443 -servername sonarr.fiora.li 2>/dev/null \
  | openssl x509 -noout -subject -issuer
```

A **production** issuer reads `...CN=YR1` (no `(STAGING)` prefix); staging reads `...(STAGING) Dastardly Durum YR1`.

#### Notes
- Port 80 is blocked externally — DNS-01 is required.
- `acme.json` (emptyDir) holds the account key and issued certificates; deleting the Traefik pod resets it to a fresh account.
- The `alloy-ingress` (`loki` ns) logs `service port not found` — harmless; its backend port is 0. Set it to a real port to silence the noise.

### VPN

Trusted devices are configured with a [wireguard client provided by Unifi](https://help.ui.com/hc/en-us/articles/115005445768-UniFi-Gateway-WireGuard-VPN-Server), which automatically connects to the VPN when the device has left the local network.

Due to the DNS being forced to route to CloudFlare's Zero Trust (in order to get the Ad Blocker blocking over VPN) some WiFi networks (typically enterprise networks) do not work, since they have their own DNS block to force users to use their own DNS entry. At this point I usually skip connecting to enterprise WiFi networks for this reason.

## Hardware

### Server Rack

| Device                                                                                                                                                        | Function                        |
|---------------------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------|
| [Raspberry Pi 5 (x5)](https://www.raspberrypi.com/products/raspberry-pi-5/)                                                                                   | Kubernetes master nodes         |
| [Unifi USW Pro Max 24 PoE](https://ca.store.ui.com/ca/en/category/all-switching/products/usw-pro-max-24-poe)                                                  | Network Switch                  |
| [Raspberry Pi 4 (x5)](https://www.raspberrypi.com/products/raspberry-pi-4-model-b/)                                                                           | Kubernetes worker nodes         |
| [Unifi UDM SE (Backup)](https://ca.store.ui.com/ca/en/category/all-cloud-gateways/products/udm-se)                                                            | Network Gateway (Backup)        |
| [Unifi UDM SE (Primary)](https://ca.store.ui.com/ca/en/category/all-cloud-gateways/products/udm-se)                                                           | Network Gateway (Primary) & NVR |
| [UniFi USP PDU Pro](https://ca.store.ui.com/ca/en/category/integrations-power-tech/collections/unifi-power-tech-power-distribution/products/usp-pdu-pro?c=CA) | Monitored power outlets         |
| [CyberPower CP1500PFCRM2U](https://www.cyberpowersystems.com/product/ups/pfc-sinewave/cp1500pfcrm2u/)                                                         | Uninterruptible Power Supply    |

### Additional Devices

| Device                                                                                                                                  | Function                     |
|-----------------------------------------------------------------------------------------------------------------------------------------|------------------------------|
| [Mac Studio](https://www.apple.com/mac-studio/)                                                                                         | Personal PC, hosts LLM       |
| [Unifi U7 Pro XG](https://ca.store.ui.com/ca/en/category/all-wifi/products/u7-pro-xg)                                                   | Access Point - Office        |
| [Unifi U7 Pro XG](https://ca.store.ui.com/ca/en/category/all-wifi/products/u7-pro-xg)                                                   | Access Point - Family Room   |
| [Unifi U7 Pro XG](https://ca.store.ui.com/ca/en/category/all-wifi/products/u7-pro-xg)                                                   | Access Point - Dining Room   |
| [Unifi U6-Mesh](https://ca.store.ui.com/ca/en/category/all-wifi/products/u6-mesh)                                                       | Access Point - Theatre       |
| [Unifi USW-Ultra](https://ca.store.ui.com/ca/en/category/switching-utility/collections/pro-ultra)                                       | Network Switch - Theatre (1) |
| [Unifi USW-Ultra](https://ca.store.ui.com/ca/en/category/switching-utility/collections/pro-ultra)                                       | Network Switch - Theatre (2) |
| [Unifi USW Flex 2.5G](https://ca.store.ui.com/ca/en/category/all-switching/products/usw-flex-2-5g-8-poe)                                | Network Switch - Garage      |
| [UP-Siren-PoE](https://ca.store.ui.com/ca/en/category/cameras-special-devices/collections/special-devices-sirens/products/up-siren-poe) | Garage Siren                 |
| [G5 PTZ](https://ca.store.ui.com/ca/en/category/all-cameras-nvrs/products/uvc-g5-ptz)                                                   | Driveway Camera              |
| [G4 Dome](https://ca.store.ui.com/ca/en/category/all-cameras-nvrs/products/uvc-g4-dome)                                                 | East Side Camera             |
| [UP FloodLight](https://ca.store.ui.com/ca/en/category/all-cameras-nvrs/products/up-floodlight)                                         | East Side Floodlight         |
| [UP FloodLight](https://ca.store.ui.com/ca/en/category/all-cameras-nvrs/products/up-floodlight)                                         | West Side Floodlight         |

## Handy Links

Here's a list of all the services that can be reached via a web portal (within the network):

- [alloy](http://alloy.fiora.li)
- [argocd](http://argo.fiora.li)
- [dawarich](http://dawarich.fiora.li)
- [romm](http://romm.fiora.li)
- [gatus](http://gatus.fiora.li)
- [grafana](http://grafana.fiora.li)
- [home-assistant](http://home-assistant.fiora.li)
- [influxdb](http://influxdb.fiora.li)
- [kromgo](http://kromgo.fiora.li)
- [linkding](http://linkding.fiora.li)
- [longhorn](http://longhorn.fiora.li)
- [metube](http://metube.fiora.li)
- [plex](http://plex.fiora.li)
- [prometheus](http://prometheus.fiora.li)
- [prowlarr](http://prowlarr.fiora.li)
- [radarr](http://radarr.fiora.li)
- [scrypted](http://scrypted.fiora.li)
- [sillytavern](http://sillytavern.fiora.li)
- [sonarr](http://sonarr.fiora.li)
- [speedtest](http://speedtest.fiora.li)
- [tautulli](http://tautulli.fiora.li)
- [transmission](http://transmission.fiora.li)
- [unifi-toolkit](http://unifi-toolkit.fiora.li)

I also use [k9s](http://k9scli.io) to easily run kubernetes commands against the cluster. Easier than remembering/aliasing kubectl commands :D
