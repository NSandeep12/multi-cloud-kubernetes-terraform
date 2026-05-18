# ------------------------------------------------------------------------------
# VNet Outputs
# ------------------------------------------------------------------------------

output "vnet_id" {
  description = "The ID of the Virtual Network"
  value       = azurerm_virtual_network.this.id
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = azurerm_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = azurerm_subnet.private[*].id
}

output "nat_gateway_ids" {
  description = "List of NAT gateway IDs"
  value       = azurerm_nat_gateway.this[*].id
}

# ------------------------------------------------------------------------------
# AKS Outputs
# ------------------------------------------------------------------------------

output "aks_cluster_endpoint" {
  description = "Endpoint (FQDN) for the AKS cluster API server"
  value       = azurerm_kubernetes_cluster.this.fqdn
}

output "aks_cluster_certificate_authority" {
  description = "Base64 encoded certificate data for the AKS cluster"
  value       = azurerm_kubernetes_cluster.this.kube_config[0].cluster_ca_certificate
  sensitive   = true
}

output "aks_cluster_name" {
  description = "Name of the AKS cluster"
  value       = azurerm_kubernetes_cluster.this.name
}

output "aks_cluster_identity_principal_id" {
  description = "Principal ID of the AKS cluster managed identity"
  value       = azurerm_kubernetes_cluster.this.identity[0].principal_id
}

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.this.name
}
