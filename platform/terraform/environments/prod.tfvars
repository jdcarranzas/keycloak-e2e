# Ambiente "productivo": imagen ya escaneada y publicada por el CI en GHCR
# (tag inmutable por commit), más recursos y 2 réplicas detrás de HAProxy.
# deploy.ps1 -Image la sobrescribe para desplegar otro commit de main.
# Secretos: NO van aquí -> TF_VAR_db_password y TF_VAR_keycloak_admin_password

environment = "prod"

frontend_subnet = "172.30.20.0/24"
backend_subnet  = "172.30.21.0/24"

db_memory_mb = 1024
db_cpus      = "1.0"

keycloak_image             = "ghcr.io/jdcarranzas/keycloak-e2e:9721d5e8fcb762347c36c47a5c6d08e5011c93a5"
keycloak_build_from_source = false

keycloak_replicas  = 2
keycloak_http_port = 8081
keycloak_log_level = "INFO"
keycloak_memory_mb = 2048
keycloak_cpus      = "2.0"

# Balanceador: único contenedor con puertos publicados (siempre en 127.0.0.1)
lb_stats_port = 8405
