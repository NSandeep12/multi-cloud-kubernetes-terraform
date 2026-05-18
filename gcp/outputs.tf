# ------------------------------------------------------------------------------
# VPC Outputs
# ------------------------------------------------------------------------------

output "vpc_id" {
  description = "The ID of the VPC network"
  value       = google_compute_network.this.id
}

output "vpc_self_link" {
  description = "The self link of the VPC network"
  value       = google_compute_network.this.self_link
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = google_compute_subnetwork.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = google_compute_subnetwork.private[*].id
}

output "nat_gateway_ids" {
  description = "List of Cloud NAT names"
  value       = google_compute_router_nat.this[*].id
}

# ------------------------------------------------------------------------------
# GKE Outputs
# ------------------------------------------------------------------------------

output "gke_cluster_endpoint" {
  description = "Endpoint for the GKE cluster API server"
  value       = google_container_cluster.this.endpoint
}

output "gke_cluster_certificate_authority" {
  description = "Base64 encoded certificate data for the GKE cluster"
  value       = google_container_cluster.this.master_auth[0].cluster_ca_certificate
  sensitive   = true
}

output "gke_cluster_name" {
  description = "Name of the GKE cluster"
  value       = google_container_cluster.this.name
}

output "gke_node_service_account_email" {
  description = "Email of the GKE node pool service account"
  value       = google_service_account.gke_nodes.email
}
