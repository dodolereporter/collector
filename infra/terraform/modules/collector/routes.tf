# Entrée HTTPS de l'application (Gateway + certificat + redirection HTTP -> HTTPS).
module "gateway" {
  source = "../https-gateway"

  name                = "collector"
  namespace           = local.ns
  hostname            = var.hostname
  tls_mode            = var.tls_mode
  cluster_issuer      = var.cluster_issuer
  letsencrypt_email   = var.letsencrypt_email
  letsencrypt_staging = var.letsencrypt_staging
}

locals {
  # En-têtes de sécurité ajoutés à chaque réponse (OWASP Secure Headers).
  security_headers = [
    { name = "Strict-Transport-Security", value = "max-age=31536000; includeSubDomains" },
    { name = "X-Content-Type-Options", value = "nosniff" },
    { name = "X-Frame-Options", value = "DENY" },
    { name = "Referrer-Policy", value = "strict-origin-when-cross-origin" },
    { name = "Permissions-Policy", value = "camera=(), microphone=(), geolocation=()" },
  ]
  headers_filter = {
    type                   = "ResponseHeaderModifier"
    responseHeaderModifier = { set = local.security_headers }
  }
}

# Limite de débit sur la connexion (anti force brute), appliquée par Traefik.
resource "kubernetes_manifest" "login_rate_limit" {
  manifest = {
    apiVersion = "traefik.io/v1alpha1"
    kind       = "Middleware"
    metadata = {
      name      = "login-rate-limit"
      namespace = local.ns
    }
    spec = {
      rateLimit = {
        average = var.login_rate_limit
        period  = "1m"
        burst   = 5
      }
    }
  }
}

locals {
  api_routes = {
    "/api/auth"          = "identity"
    "/api/items"         = "catalog"
    "/api/orders"        = "order"
    "/api/notifications" = "notification"
  }
}

# Routage : /api/<domaine> -> le bon microservice, tout le reste -> Next.js.
resource "kubernetes_manifest" "app_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "collector"
      namespace = local.ns
    }
    spec = {
      parentRefs = [{ name = module.gateway.gateway_name, sectionName = module.gateway.https_section }]
      hostnames  = [var.hostname]
      rules = concat(
        [{
          matches = [{ path = { type = "Exact", value = "/api/auth/login" } }]
          filters = [
            local.headers_filter,
            {
              type = "ExtensionRef"
              extensionRef = {
                group = "traefik.io"
                kind  = "Middleware"
                name  = kubernetes_manifest.login_rate_limit.manifest.metadata.name
              }
            },
          ]
          backendRefs = [{ name = kubernetes_service_v1.this["identity"].metadata[0].name, port = 8080 }]
        }],
        [for path, svc in local.api_routes : {
          matches     = [{ path = { type = "PathPrefix", value = path } }]
          filters     = [local.headers_filter]
          backendRefs = [{ name = kubernetes_service_v1.this[svc].metadata[0].name, port = 8080 }]
        }],
        [{
          matches     = [{ path = { type = "PathPrefix", value = "/" } }]
          filters     = [local.headers_filter]
          backendRefs = [{ name = kubernetes_service_v1.this["web"].metadata[0].name, port = 3000 }]
        }],
      )
    }
  }
}
