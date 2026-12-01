# Configure the Google Cloud provider
provider "google" {
  # The GCP project to use
  project = var.GOOGLE_PROJECT
  # The GCP region to deploy resources in
  region  = var.GOOGLE_REGION
}

# Create the GKE (Google Kubernetes Engine) cluster
resource "google_container_cluster" "this" {
  # Name of the cluster
  name     = var.GKE_CLUSTER_NAME
  # Location (region) for the cluster
  location = var.GOOGLE_REGION

  # No default node pool: nodes come from the custom node pool below
  # (needs GKE 1.36.4-gke.1469000+; replaces remove_default_node_pool)
  initial_node_count = 0

  # The provider defaults to true, which makes terraform destroy fail on the cluster
  deletion_protection = false

  # Workload Identity configuration for GKE
  workload_identity_config {
    workload_pool = "${var.GOOGLE_PROJECT}.svc.id.goog"
  }
}

# Create a custom node pool for the GKE cluster
resource "google_container_node_pool" "this" {
  # Name of the node pool
  name       = var.GKE_POOL_NAME
  # GCP project to use (derived from the cluster)
  project    = google_container_cluster.this.project
  # Attach node pool to the created cluster
  cluster    = google_container_cluster.this.name
  # Location (region)
  location   = google_container_cluster.this.location
  # Number of nodes in the pool
  node_count = var.GKE_NUM_NODES

  # Node configuration
  node_config {
    # Machine type for the nodes
    machine_type = var.GKE_MACHINE_TYPE

    # Expose the GKE metadata server to pods (Workload Identity)
    workload_metadata_config {
      mode = "GKE_METADATA"
    }
  }
}

# Module to authenticate with GKE cluster using native Terraform module
module "gke_auth" {
  depends_on = [
    google_container_cluster.this
  ]
  # Source of the module (Terraform Registry)
  source       = "terraform-google-modules/kubernetes-engine/google//modules/auth"
  version      = ">= 24.0.0"
  # Project and cluster details for authentication
  project_id   = var.GOOGLE_PROJECT
  cluster_name = google_container_cluster.this.name
  location     = var.GOOGLE_REGION
}

# Data source to retrieve the current Google client configuration
data "google_client_config" "current" {}

# Data source to fetch details about the created GKE cluster
data "google_container_cluster" "main" {
  # Name of the cluster
  name     = google_container_cluster.this.name
  # Location (region)
  location = var.GOOGLE_REGION
}
