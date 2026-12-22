locals {
  # Prefijo común para que dev y prod convivan en el mismo host sin chocar.
  name_prefix = "${var.project_name}-${var.environment}"

  # Etiquetas que llevan todos los recursos (trazabilidad y políticas).
  common_labels = {
    "project"     = var.project_name
    "environment" = var.environment
    "managed-by"  = "terraform"
    "team"        = "grupo-3"
  }

  # Carpeta platform/; el contexto de build es platform/image, donde está el Dockerfile.
  repo_root = abspath("${path.root}/..")

  # versions.env (raíz del repo): única fuente de versiones (KC-04, ADR-0001).
  versions = {
    for line in split("\n", replace(file("${path.root}/../../versions.env"), "\r", "")) :
    split("=", line)[0] => join("=", slice(split("=", line), 1, length(split("=", line))))
    if can(regex("^[A-Z][A-Z0-9_]*=", line))
  }
  postgres_image = coalesce(var.postgres_image, local.versions["POSTGRES_IMAGE"])
  lb_image       = coalesce(var.lb_image, local.versions["HAPROXY_IMAGE"])
}
