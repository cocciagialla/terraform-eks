terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      # >= 6.0.0 richiesto dal modulo upstream terraform-aws-modules/eks/aws v21.24.1 (era
      # "< 6.0.0" quando il modulo eks era pinnato a v20.36.0, aggiornato insieme il 2026-08-06).
      version = ">= 6.0.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.10"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.4.1"
    }
    kubectl = {
      source  = "alekc/kubectl"
      version = "~> 2.0"
    }
  }
}
