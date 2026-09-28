# Provider "kubernetes" configurato sugli output diretti di module.eks, non su
# data "aws_eks_cluster" con var.cluster_name + un depends_on da commentare/decommentare a mano
# (comportamento precedente: serviva depends_on = [module.eks.eks_managed_node_groups] alla
# primissima creazione del cluster, altrimenti "cluster not found" perché il data source veniva
# letto prima che il cluster esistesse — ma lo stesso depends_on andava rimosso sui plan successivi,
# altrimenti rompeva il plan su un cluster già esistente). Risolto strutturalmente, senza introdurre
# alcun depends_on: cluster_endpoint/cluster_certificate_authority_data sono output di module.eks
# derivati dalla risorsa aws_eks_cluster effettivamente creata (non un semplice passthrough di
# var.cluster_name) — Terraform li sequenzia quindi da solo dopo la creazione del cluster.
# Lo stesso vale per data.aws_eks_cluster_auth.this sotto: usa module.eks.cluster_name (anch'esso
# derivato dalla risorsa reale) invece di var.cluster_name, che sarebbe già "known" prima ancora
# che il cluster esista e non fornirebbe alcuna dipendenza reale. Nessun data "aws_eks_cluster"
# separato: host/CA vengono presi direttamente da module.eks, che li espone già.
provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.this.token
}

data "aws_eks_cluster_auth" "this" {
  name = module.eks.cluster_name
}

locals {
  tags = {
    env         = var.environment
    repo        = var.cluster_repo
    repo_ver    = var.cluster_repo_ver
    project     = var.project_name
  }
}

# Modulo upstream aggiornato a v21.24.1 (da v20.36.0) il 2026-08-06 — la v20 è un'intera major
# version indietro rispetto all'ultima release disponibile. Gli argomenti passati sotto usano già
# i nomi v21 (de-prefissati rispetto a v20: cluster_name->name, cluster_version->kubernetes_version,
# cluster_endpoint_public_access->endpoint_public_access, cluster_enabled_log_types->enabled_log_types,
# cluster_addons->addons) — verificati sul codice sorgente reale del modulo (variables.tf/outputs.tf/
# README @ tag v21.24.1), non assunti da training data. L'interfaccia PUBBLICA di questo wrapper
# (var.cluster_name, var.cluster_version, ecc.) resta invariata: sono nostre variabili, non
# rinominate solo perché l'upstream ha rinominato le proprie.
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.24.1"

  name                    = var.cluster_name
  kubernetes_version      = var.cluster_version
  endpoint_public_access  = true
  enabled_log_types       = []

  addons = {
    coredns = {
      most_recent = false
      addon_version = var.cluster_addons_version.coredns
    }
    kube-proxy = {
      most_recent = false
      addon_version = var.cluster_addons_version.kube-proxy
    }
    vpc-cni = {
      # Specify the VPC CNI addon should be deployed before compute to ensure
      # the addon is configured before data plane compute resources are created
      # See README for further details
      before_compute = true
      most_recent    = false # To ensure access to the latest settings provided
      addon_version  = var.cluster_addons_version.vpc-cni #"v1.18.3-eksbuild.3"
      configuration_values = jsonencode({
        env = {
          # Reference docs https://docs.aws.amazon.com/eks/latest/userguide/cni-increase-ip-addresses.html
          ENABLE_PREFIX_DELEGATION = "true"
          WARM_PREFIX_TARGET       = "1"
        }
        enableNetworkPolicy = "true"
      })
    }
    aws-ebs-csi-driver = {
      most_recent = false
      addon_version = var.cluster_addons_version.aws-ebs-csi-driver
      service_account_role_arn = module.ebs_csi_irsa.iam_role_arn
    }
  }

  vpc_id                   = var.vpc_id
  subnet_ids               = var.subnet_ids

  node_security_group_additional_rules = {
    node_to_node_all_ingress = {
      self = true
      description = "[CUSTOM] Node to node all ingress traffic"
      protocol = "all"
      from_port = 0
      to_port = 0
      type = "ingress"
    }
  }

  eks_managed_node_groups = var.eks_managed_node_groups

  # EKS Access Entries nativi (meccanismo moderno, sostituisce il ConfigMap aws-auth legacy
  # gestito sotto da module.aws_auth). Vuoto di default: nessun impatto sugli ambienti che non
  # valorizzano var.access_entries.
  access_entries = var.access_entries

  # Cluster access entry
  # To add the current caller identity as an administrator
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions

  tags = local.tags
}

# Meccanismo legacy (ConfigMap aws-auth). Attivo di default per compatibilita' con gli ambienti
# esistenti (findernet-cloud/prod, bakeca/prod) - mettere var.manage_aws_auth_configmap=false per
# usare esclusivamente gli Access Entries nativi sopra (consigliato per i nuovi ambienti, AWS
# sconsiglia di mescolare i due meccanismi sullo stesso cluster).
# Pinnato deliberatamente a v20.36.0 (non v21, a differenza di module.eks sopra): il submodulo
# aws-auth e' stato rimosso del tutto in v21 upstream. Ogni "module" ha una propria source/version
# indipendente anche quando punta allo stesso repo, quindi module.eks puo' stare su v21 mentre
# questo resta su v20.36.0 senza conflitti - nessun impatto sul cluster gestito da module.eks.
module "aws_auth" {
  count = var.manage_aws_auth_configmap ? 1 : 0

  source = "terraform-aws-modules/eks/aws//modules/aws-auth"
  version = "20.36.0"
  manage_aws_auth_configmap = true
  aws_auth_users = var.aws_auth_users
}

module "ebs_csi_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 4.12"

  role_name             = "${var.cluster_name}-ebs-csi"
  attach_ebs_csi_policy = true

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }

  tags = local.tags
}

resource "kubernetes_service_account" "ebs_csi_driver" {
  metadata {
    name      = "ebs-csi-controller-sa"
    namespace = "kube-system"
    annotations = {
      "eks.amazonaws.com/role-arn" = module.ebs_csi_irsa.iam_role_arn
    }
  }
}
