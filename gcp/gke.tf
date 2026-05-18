# ------------------------------------------------------------------------------
# GKE Service Account
# ------------------------------------------------------------------------------

resource "google_service_account" "gke_nodes" {
  account_id   = "${local.name_prefix}-nodes"
  display_name = "GKE Node Pool Service Account for ${local.name_prefix}"
  project      = var.project_id
}

resource "google_project_iam_member" "gke_log_writer" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

resource "google_project_iam_member" "gke_metric_writer" {
  project = var.project_id
  role    = "roles/monitoring.metricWriter"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

resource "google_project_iam_member" "gke_monitoring_viewer" {
  project = var.project_id
  role    = "roles/monitoring.viewer"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

resource "google_project_iam_member" "gke_artifact_reader" {
  project = var.project_id
  role    = "roles/artifactregistry.reader"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# ------------------------------------------------------------------------------
# GKE Cluster
# ------------------------------------------------------------------------------

resource "google_container_cluster" "this" {
  name     = local.name_prefix
  location = var.region
  project  = var.project_id

  min_master_version = var.kubernetes_version

  # Use the first private subnet for the cluster
  network    = google_compute_network.this.id
  subnetwork = google_compute_subnetwork.private[0].id

  # VPC-native cluster using secondary ranges
  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  # Remove default node pool and manage separately
  remove_default_node_pool = true
  initial_node_count       = 1

  # Private cluster config - nodes have no public IPs
  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  # Master authorized networks
  master_authorized_networks_config {
    cidr_blocks {
      cidr_block   = "0.0.0.0/0"
      display_name = "All (restrict in production)"
    }
  }

  # Workload Identity
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  # Network policy
  network_policy {
    enabled  = true
    provider = "CALICO"
  }

  addons_config {
    network_policy_config {
      disabled = false
    }
  }

  resource_labels = local.common_labels
}

# ------------------------------------------------------------------------------
# GKE Node Pool
# ------------------------------------------------------------------------------

resource "google_container_node_pool" "primary" {
  name     = "${local.name_prefix}-primary"
  location = var.region
  cluster  = google_container_cluster.this.name
  project  = var.project_id

  node_locations = var.zones

  initial_node_count = var.node_desired_count

  autoscaling {
    min_node_count = var.node_min_count
    max_node_count = var.node_max_count
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }

  node_config {
    machine_type = var.node_machine_type
    disk_size_gb = 100
    disk_type    = "pd-standard"

    service_account = google_service_account.gke_nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    tags = ["gke-node", local.name_prefix]

    labels = local.common_labels

    metadata = {
      disable-legacy-endpoints = "true"
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }
  }
}
