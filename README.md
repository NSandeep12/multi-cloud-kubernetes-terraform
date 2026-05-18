# Multi-Cloud Kubernetes Infrastructure — Terraform Modules

Production-ready Terraform modules for deploying managed Kubernetes clusters with full networking infrastructure across AWS, Azure, and GCP.

## What This Deploys

Each cloud provider module provisions:

- **Virtual network** with public and private subnets across 3 availability zones
- **Internet gateway** for public subnet egress
- **NAT gateway** with a toggle between single (cost-saving) or one-per-AZ (high availability)
- **Route tables** properly associated to public and private subnets
- **Network flow logs** with configurable retention (default: 14 days)
- **Managed Kubernetes cluster** deployed in private subnets
- **Managed node group/pool** with autoscaling
- **IAM roles and security policies** following least-privilege principles

## Project Structure

```
.
├── README.md
├── aws/                    # Amazon Web Services (EKS)
│   ├── main.tf             # VPC, subnets, IGW, NAT, route tables, flow logs
│   ├── eks.tf              # EKS cluster, managed node group, IAM, security groups
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
├── azure/                  # Microsoft Azure (AKS)
│   ├── main.tf             # VNet, subnets, NAT gateway, NSGs, flow logs
│   ├── aks.tf              # AKS cluster with system-assigned identity
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
└── gcp/                    # Google Cloud Platform (GKE)
    ├── main.tf             # VPC, subnets, Cloud NAT, firewall rules, flow logs
    ├── gke.tf              # GKE cluster, node pool, service account
    ├── variables.tf
    ├── outputs.tf
    └── terraform.tfvars.example
```

## Common Variables (All Providers)

| Variable | Description | Default |
|----------|-------------|---------|
| `environment` | Environment name (dev, staging, prod) | — (required) |
| `single_nat_gateway` | Use one NAT for all zones (true) or one per zone (false) | `true` |
| `flow_log_retention_days` | Days to retain network flow logs | `14` |
| `kubernetes_version` | Kubernetes version | `1.29` |
| `node_desired_count` | Desired worker node count | `2` |
| `node_min_count` | Minimum worker nodes (autoscaling) | `1` |
| `node_max_count` | Maximum worker nodes (autoscaling) | `4` |

## Outputs (All Providers)

| Output | Description |
|--------|-------------|
| VPC/VNet ID | Network identifier |
| Public subnet IDs | Subnets with internet access |
| Private subnet IDs | Subnets for Kubernetes nodes |
| NAT gateway IDs | NAT resource identifiers |
| Cluster endpoint | Kubernetes API server URL |
| Cluster CA certificate | TLS certificate for cluster auth |

---

## AWS (EKS)

### Key Highlights

- **EKS Managed Node Group** — AWS handles node provisioning, patching, and lifecycle
- **VPC with EKS-aware tagging** — Subnets tagged with `kubernetes.io/role/elb` and `kubernetes.io/role/internal-elb` for automatic load balancer placement
- **IAM Roles** — Separate roles for the cluster control plane and worker nodes with AWS managed policies
- **Security Groups** — Dedicated SGs for cluster and nodes with rules scoped to control-plane ↔ node communication
- **VPC Flow Logs** — Sent to CloudWatch Logs with a dedicated IAM role

### AWS-Specific Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `vpc_cidr` | VPC CIDR block | `10.0.0.0/16` |
| `availability_zones` | AZs to deploy into | `us-east-1a/b/c` |
| `node_instance_type` | EC2 instance type | `t3.medium` |
| `cluster_name` | EKS cluster name | `eks-cluster` |

### Usage

```bash
cd aws
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
terraform init
terraform plan
terraform apply
```

---

## Azure (AKS)

### Key Highlights

- **System-Assigned Managed Identity** — No service principal secrets to manage; Azure handles credential rotation
- **Azure CNI networking** — Pods receive VNet IP addresses directly for native network integration
- **Calico network policy** — Pod-level traffic control within the cluster
- **NSG Flow Logs with Traffic Analytics** — Flow data sent to Log Analytics workspace for visualization and querying
- **NAT Gateway** — Standard SKU with zone-aware public IPs

### Azure-Specific Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `vnet_cidr` | Virtual Network CIDR | `10.0.0.0/16` |
| `location` | Azure region | `eastus` |
| `node_vm_size` | VM size for nodes | `Standard_D2s_v3` |
| `cluster_name` | AKS cluster name | `aks-cluster` |

### Usage

```bash
cd azure
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
terraform init
terraform plan
terraform apply
```

---

## GCP (GKE)

### Key Highlights

- **VPC-Native Cluster** — Uses alias IP ranges (secondary ranges) for pods and services, required for private GKE
- **Private Cluster** — Nodes have no public IPs; all egress routes through Cloud NAT
- **Workload Identity** — Secure pod-to-GCP-service authentication without exported keys
- **Dedicated Service Account** — Least-privilege IAM bindings for logging, monitoring, and artifact registry
- **Cloud NAT + Cloud Router** — Managed NAT with automatic IP allocation
- **Subnet-level flow logs** — Captured at the VPC subnet layer with configurable retention via Cloud Logging buckets

### GCP-Specific Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `project_id` | GCP project ID | — (required) |
| `region` | GCP region | `us-central1` |
| `zones` | Zones within the region | `us-central1-a/b/c` |
| `node_machine_type` | Machine type for nodes | `e2-standard-2` |
| `pods_cidr` | Secondary range for pods | `10.10.0.0/16` |
| `services_cidr` | Secondary range for services | `10.20.0.0/16` |
| `cluster_name` | GKE cluster name | `gke-cluster` |

### Usage

```bash
cd gcp
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
terraform init
terraform plan
terraform apply
```

---

## Cross-Provider Comparison

| Concept | AWS | Azure | GCP |
|---------|-----|-------|-----|
| Network | VPC | Virtual Network | VPC Network |
| Internet access | Internet Gateway | Built-in routing | Implicit |
| NAT | NAT Gateway + EIP | NAT Gateway + Public IP | Cloud NAT + Cloud Router |
| Flow logs | CloudWatch Logs | NSG Flow Logs → Log Analytics | Subnet flow logs → Cloud Logging |
| Kubernetes | EKS | AKS | GKE |
| Identity | IAM Roles | Managed Identity | Service Account |
| Network policy | Security Groups | NSGs + Calico | Firewall Rules + Calico |
| Pod networking | VPC CNI (optional) | Azure CNI | VPC-Native (alias IPs) |

## Estimated Monthly Cost (Default Configuration)

The estimates below assume the default module configuration: **2 worker nodes**, **single NAT gateway**, running 24/7 for 730 hours/month in a standard region. Prices are on-demand, USD, and exclude data transfer/egress charges which vary by workload.

### Cost Breakdown

| Component | AWS (us-east-1) | Azure (East US) | GCP (us-central1) |
|-----------|-----------------|-----------------|-------------------|
| **Cluster control plane** | $0.10/hr → ~$73/mo | Free tier: $0/mo | $0.10/hr → ~$73/mo |
| | | Standard tier: $0.10/hr → ~$73/mo | (free tier covers 1 zonal cluster) |
| **Worker nodes (×2)** | t3.medium: $0.0416/hr × 2 → ~$61/mo | Standard_D2s_v3: $0.096/hr × 2 → ~$140/mo | e2-standard-2: $0.067/hr × 2 → ~$98/mo |
| **NAT gateway (×1)** | $0.045/hr → ~$33/mo | $0.045/hr → ~$33/mo | ~$0.044/VM/hr (2 VMs) → ~$64/mo |
| **NAT data processing** | $0.045/GB | $0.045/GB | $0.045/GB |
| **VPC/VNet** | Free | Free | Free |
| **Public IPs** | Free (in-use EIP) | ~$0.0036/hr → ~$3/mo | Included with Cloud NAT |
| **Flow logs storage** | ~$0.50/GB ingested | ~$2.76/GB (Log Analytics) | ~$0.50/GB ingested |

### Estimated Monthly Total (Baseline, Minimal Traffic)

| | AWS | Azure | GCP |
|--|-----|-------|-----|
| **Control plane** | $73 | $0 (Free) / $73 (Standard) | $73 (or $0 with free tier) |
| **Compute (2 nodes)** | $61 | $140 | $98 |
| **NAT** | $33 | $33 | $64 |
| **Other (IPs, logs)** | ~$5 | ~$8 | ~$5 |
| **Total** | **~$172/mo** | **~$181–$254/mo** | **~$167–$240/mo** |

> **Notes:**
> - AWS EKS always charges $0.10/hr for the control plane. Azure AKS Free tier has no SLA; use Standard ($0.10/hr) for production. GCP GKE offers a free tier for one zonal/Autopilot cluster per billing account ($74.40/mo credit).
> - Setting `single_nat_gateway = false` (one per AZ) multiplies NAT costs by 3.
> - Node costs scale linearly with `node_desired_count`. Reserved/committed-use pricing can reduce compute costs 30–60%.
> - GCP Cloud NAT pricing is per-VM-hour rather than a flat gateway fee, so it scales with node count.
> - Data processing charges ($0.045/GB across all three) can dominate costs for high-traffic workloads.
>
> *Prices sourced from official provider pricing pages as of early 2025. Always verify with the provider's pricing calculator for your specific region and configuration.*

## Cost Optimization Tips

- Set `single_nat_gateway = true` for non-production environments to reduce NAT costs
- Use smaller instance types in dev (e.g., `t3.small`, `Standard_B2s`, `e2-small`)
- Set `node_min_count = 0` if workloads can tolerate scale-from-zero delays
- Flow log retention of 7 days is often sufficient for dev environments

## Prerequisites

- Terraform >= 1.0
- Authenticated CLI for your target provider (`aws configure`, `az login`, `gcloud auth`)
- Sufficient IAM permissions to create networking and Kubernetes resources
