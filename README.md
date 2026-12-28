# k8s-platform

GitOps repo for the OKE free-tier cluster (`odinux-free-k8s-cluster`).
ArgoCD is installed by `odinxux-odinux_oci/02_platform_bootstrap`, which creates a root app watching `apps/`.
Everything in this repo is applied by ArgoCD - don't `kubectl apply` by hand.

## Layout

```
apps/                      # root app-of-apps: one ArgoCD Application per component
  metrics-server.yaml      # wave 0  kubectl top / HPA
  cert-manager.yaml        # wave 0  TLS certificates (Let's Encrypt)
  external-secrets.yaml    # wave 0  OCI Vault -> k8s Secrets
  traefik.yaml             # wave 1  ingress controller behind a free OCI Network Load Balancer
  platform-config.yaml     # wave 2  -> config/
  external-dns.yaml        # wave 3  Cloudflare DNS records from Ingress hosts
  k8s-monitoring.yaml      # wave 3  Grafana Alloy: cluster/node metrics, events, pod logs -> Grafana Cloud
  services.yaml            # wave 10 ApplicationSet: one app per folder in services/
values/                    # Helm values for each chart
config/                    # ClusterSecretStore, ExternalSecrets, ClusterIssuers
services/                  # YOUR services go here (folder name = namespace)
examples/hello/            # smoke test for the full chain
```

## First-time setup

1. **Before Terraform:** fill in domain and email, push:
   ```bash
   DOMAIN=odinux.org            # your Cloudflare zone
   EMAIL=odinux@gmail.com         # Let's Encrypt account email
   grep -rl --exclude=README.md -e DOMAIN_CHANGE_ME -e ACME_EMAIL_CHANGE_ME . \
     | xargs sed -i -e "s/DOMAIN_CHANGE_ME/$DOMAIN/g" -e "s/ACME_EMAIL_CHANGE_ME/$EMAIL/g"
   git add -A && git commit -m "Set domain and email" && git push
   ```
   If you fork/rename the repo, also replace `https://github.com/odinxux/k8s-platform.git` in `apps/`.
2. `terraform apply` in `odinxux-odinux_oci/02_platform_bootstrap` (creates the vault, installs ArgoCD).
   ArgoCD starts syncing right away; `platform-config` and `external-dns` will show errors until steps 3-4 are done - that's expected, they retry.
3. Create a Cloudflare API token: *My Profile → API Tokens → Create Token → "Edit zone DNS"* template,
   limited to your zone (needs `Zone:DNS:Edit` and `Zone:Zone:Read`). Put it in OCI Vault with the command from
   `terraform output set_secret_commands` in `02_platform_bootstrap`.
4. **After Terraform:** fill in the vault OCID, push:
   ```bash
   VAULT=$(terraform -chdir=../odinxux-odinux_oci/02_platform_bootstrap output -raw vault_id)
   sed -i "s/VAULT_OCID_CHANGE_ME/$VAULT/" config/cluster-secret-store.yaml
   git commit -am "Set OCI vault id" && git push
   ```
5. Watch ArgoCD sync, in order: `kubectl -n argocd get applications -w`

## Checks

```bash
kubectl get clustersecretstore oci-vault                 # STATUS Valid
kubectl -n external-dns get externalsecret,secret        # SecretSynced
kubectl get clusterissuer                                # READY True
kubectl -n traefik get svc traefik                       # EXTERNAL-IP = NLB public IP
kubectl top nodes                                        # metrics-server
```

Then copy `examples/hello` to `services/hello`, push, and open `https://hello.<domain>`
(staging cert = browser warning is expected; switch the annotation to `letsencrypt-prod`).

## Adding a service

Create `services/<name>/` with manifests (or a `kustomization.yaml` / Helm chart), push. The ApplicationSet
creates an ArgoCD app `<name>` in namespace `<name>`. For a public URL add an Ingress like the hello example.
For secrets: create the secret in OCI Vault (the platform vault) and add an `ExternalSecret` pointing at `oci-vault`.

## Monitoring (Grafana Cloud)

`k8s-monitoring` (Grafana Kubernetes Monitoring chart v4, values in `values/k8s-monitoring.yaml`) sends
cluster metrics (kube-state-metrics, kubelet, cAdvisor), node metrics (node-exporter), Kubernetes events
and all pod logs to the Grafana Cloud stack **freetv**. Pods annotated `k8s.grafana.com/scrape: "true"`
are scraped too. No local Prometheus and no PVC.

Credentials: two OCI Vault secrets (placeholders created by `02_platform_bootstrap/vault.tf`),
synced into namespace `monitoring` by `config/externalsecret-grafana-cloud.yaml`:

| Vault secret | Grafana Cloud token scope |
|---|---|
| `grafana-cloud-metrics-token` | metrics:write |
| `grafana-cloud-logs-token` | logs:write |

```bash
kubectl -n monitoring get externalsecret,secret      # SecretSynced, grafana-cloud-metrics/-logs
kubectl -n monitoring get pods                       # alloy-metrics, alloy-logs (1 per node), alloy-singleton, kube-state-metrics, node-exporter
```
In Grafana: *Observability -> Kubernetes* (cluster `odinux-free-k8s-cluster`), Explore `{cluster="odinux-free-k8s-cluster"}` for logs.
Check *Administration -> Usage* after the first day - Grafana Cloud Free limits active metric series.

## Free-tier budget notes

- **Compute**: 2 × (2 OCPU / 12 GB) ARM nodes. Images must support `linux/arm64`.
- **Block storage**: 200 GB total, the two boot volumes use ~94 GB, each PVC is ≥ 50 GB → room for ~2 PVCs.
- **Load balancing**: only use NLBs (`oci.oraclecloud.com/load-balancer-type: "nlb"`). Route everything through Traefik
  rather than creating more `LoadBalancer` Services.

## Versions

Chart versions are semver ranges inside the current major. After the first successful sync, pin exact versions
(ArgoCD shows the resolved version per app) so upgrades are deliberate commits.

###V2.8.0
app runs on the oci k8s cluster
sms recevier listen at https://sms.odinux.org/sms

local dec address https://probable-bison-finer.ngrok-free.app/sms stopped