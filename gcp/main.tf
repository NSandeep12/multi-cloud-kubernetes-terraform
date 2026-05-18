terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  name_prefix       = "${var.environment}-${var.cluster_name}"
  nat_gateway_count = var.single_nat_gateway ? 1 : length(var.zones)

  common_labels = merge(var.labels, {
    environment = var.environment
    managed-by  = "terraform"
    cluster     = var.cluster_name
  })
}

# ------------------------------------------------------------------------------
# VPC Network
# ------------------------------------------------------------------------------

resource "google_compute_network" "this" {
  name                    = "${local.name_prefix}-vpc"
  auto_create_subnetworks = false
  project                 = var.project_id
}

# ------------------------------------------------------------------------------
# Public Subnets
# ------------------------------------------------------------------------------

resource "google_compute_subnetwork" "public" {
  count = length(var.zones)

  name          = "${local.name_prefix}-public-${count.index}"
  ip_cidr_range = var.public_subnet_cidrs[count.index]
  region        = var.region
  network       = google_compute_network.this.id
  project       = var.project_id

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# ------------------------------------------------------------------------------
# Private Subnets (for GKE nodes)
# ------------------------------------------------------------------------------

resource "google_compute_subnetwork" "private" {
  count = length(var.zones)

  name                     = "${local.name_prefix}-private-${count.index}"
  ip_cidr_range            = var.private_subnet_cidrs[count.index]
  region                   = var.region
  network                  = google_compute_network.this.id
  project                  = var.project_id
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = cidrsubnet(var.pods_cidr, 2, count.index)
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = cidrsubnet(var.services_cidr, 2, count.index)
  }

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# ------------------------------------------------------------------------------
# Cloud Router (required for Cloud NAT)
# ------------------------------------------------------------------------------

resource "google_compute_router" "this" {
  count = local.nat_gateway_count

  name    = "${local.name_prefix}-router-${count.index}"
  region  = var.region
  network = google_compute_network.this.id
  project = var.project_id
}

# ------------------------------------------------------------------------------
# Cloud NAT (single or one per zone)
# ------------------------------------------------------------------------------

resource "google_compute_router_nat" "this" {
  count = local.nat_gateway_count

  name                               = "${local.name_prefix}-nat-${count.index}"
  router                             = google_compute_router.this[count.index].name
  region                             = var.region
  project                            = var.project_id
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  dynamic "subnetwork" {
    for_each = var.single_nat_gateway ? google_compute_subnetwork.private[*].id : [google_compute_subnetwork.private[count.index].id]
    content {
      name                    = subnetwork.value
      source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
    }
  }

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# ------------------------------------------------------------------------------
# Firewall Rules
# ------------------------------------------------------------------------------

resource "google_compute_firewall" "allow_internal" {
  name    = "${local.name_prefix}-allow-internal"
  network = google_compute_network.this.id
  project = var.project_id

  allow {
    protocol = "tcp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "udp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "icmp"
  }

  source_ranges = concat(var.private_subnet_cidrs, var.public_subnet_cidrs)
}

resource "google_compute_firewall" "allow_health_checks" {
  name    = "${local.name_prefix}-allow-health-checks"
  network = google_compute_network.this.id
  project = var.project_id

  allow {
    protocol = "tcp"
  }

  # Google health check IP ranges
  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]
  target_tags   = ["gke-node"]
}

# ------------------------------------------------------------------------------
# VPC Flow Logs Sink (to Cloud Logging with retention)
# ------------------------------------------------------------------------------

resource "google_logging_project_sink" "flow_logs" {
  name        = "${local.name_prefix}-flow-log-sink"
  project     = var.project_id
  destination = "logging.googleapis.com/projects/${var.project_id}/locations/global/buckets/${google_logging_project_bucket_config.flow_logs.bucket_id}"
  filter      = "resource.type=\"gce_subnetwork\" AND log_name:\"compute.googleapis.com/vpc_flows\""

  unique_writer_identity = true
}

resource "google_logging_project_bucket_config" "flow_logs" {
  project        = var.project_id
  location       = "global"
  bucket_id      = "${local.name_prefix}-flow-logs"
  retention_days = var.flow_log_retention_days
}
