# ------------------------------------------------------------------------------
# AKS Cluster
# ------------------------------------------------------------------------------

resource "azurerm_kubernetes_cluster" "this" {
  name                = local.name_prefix
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  dns_prefix          = local.name_prefix
  kubernetes_version  = var.kubernetes_version

  default_node_pool {
    name                = "default"
    node_count          = var.node_desired_count
    min_count           = var.node_min_count
    max_count           = var.node_max_count
    vm_size             = var.node_vm_size
    enable_auto_scaling = true
    vnet_subnet_id      = azurerm_subnet.private[0].id
    zones               = var.availability_zones

    tags = local.common_tags
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin    = "azure"
    network_policy    = "calico"
    load_balancer_sku = "standard"
    service_cidr      = "10.1.0.0/16"
    dns_service_ip    = "10.1.0.10"
  }

  tags = local.common_tags
}

# ------------------------------------------------------------------------------
# Role Assignment - AKS needs Network Contributor on the VNet for CNI
# ------------------------------------------------------------------------------

resource "azurerm_role_assignment" "aks_network_contributor" {
  scope                = azurerm_virtual_network.this.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_kubernetes_cluster.this.identity[0].principal_id
}
