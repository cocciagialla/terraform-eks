# tflint-ignore: terraform_unused_declarations
variable "cluster_name" {
  description = "Name of cluster"
  type        = string
  default     = ""
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = ""
}

variable "environment" {
  description = "Env of the cluster"
  type        = string
  default     = ""
}

variable "cluster_version" {
  description = "K8S version of cluster"
  type        = string
  default     = ""
}

variable "cluster_repo" {
  description = "Git repo used to create the cluster"
  type        = string
  default     = ""
}

variable "cluster_repo_ver" {
  description = "Git repo version used to create the cluster"
  type        = string
  default     = ""
}

variable "vpc_id" {
  description = "VPC Id"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnets (private or public) Ids for the cluster and worker nodes"
  type        = list(string)
  default     = []
}

variable "self_managed_node_groups" {
  description = "Self-Managed node groups definition"
  type        = any
  default     = {}
}


variable "eks_managed_node_groups" {
  description = "EKS-Managed node groups definition"
  type        = any
  default     = {}
}

variable "aws_auth_users" {
  description = "AWS users to authorize to access the Cluster (legacy aws-auth ConfigMap, vedi var.manage_aws_auth_configmap)"
  type =list(object({
    userarn       = string
    username      = string
    groups  = list(string)
  }))
  # Default vuoto aggiunto 2026-08-06: necessario per gli ambienti con manage_aws_auth_configmap=false
  # (es. kiwici/prod) che non lo valorizzano in env_vars.hcl perché non usano il ConfigMap legacy.
  # Nessun impatto sugli ambienti esistenti, che lo passano già esplicitamente (es. purple/prod).
  default = []
}

variable "cluster_addons_version" {
  description = "The version for each addon of the cluster"
  type =object({
    coredns             = string
    kube-proxy          = string
    vpc-cni             = string
    aws-ebs-csi-driver  = string
  })
}

# EKS Access Entries nativi (meccanismo moderno, alternativo al ConfigMap aws-auth legacy). Vuoto
# di default: nessun impatto sugli ambienti che non li valorizzano. Ripristinata 2026-08-06 dopo
# un revert accidentale del file — vedi anche var.manage_aws_auth_configmap sotto.
variable "access_entries" {
  description = "Map of EKS access entries (meccanismo nativo, sostituisce il ConfigMap aws-auth legacy)"
  type        = any
  default     = {}
}

# true di default per compatibilita' con gli ambienti esistenti (findernet-cloud/prod, bakeca/prod)
# che gestiscono ancora l'accesso via ConfigMap aws-auth legacy - mettere false per usare solo gli
# Access Entries nativi sopra (raccomandato per i nuovi ambienti, AWS sconsiglia di mescolare i due
# meccanismi sullo stesso cluster).
variable "manage_aws_auth_configmap" {
  description = "Se true, gestisce il ConfigMap aws-auth legacy tramite il submodulo aws-auth (oltre/invece degli Access Entries nativi)"
  type        = bool
  default     = true
}

# true di default (comportamento invariato per gli ambienti esistenti, che non la valorizzano):
# concede automaticamente admin a chi lancia l'apply, tramite un access entry "cluster_creator"
# gestito dal modulo. Mettere false quando lo stesso principal e' gia' coperto esplicitamente da
# var.access_entries (come kiwici/prod, dove risulterebbe duplicato - AWS EKS rifiuta due access
# entry per lo stesso principal_arn sullo stesso cluster, ResourceInUseException).
variable "enable_cluster_creator_admin_permissions" {
  description = "Se true, concede automaticamente admin all'identita' che esegue l'apply (access entry cluster_creator)"
  type        = bool
  default     = true
}


