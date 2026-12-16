# Une entrée HTTPS complète pour un nom DNS :
#   Gateway (HTTP + HTTPS) + certificat cert-manager + redirection HTTP -> HTTPS.
# Les routes applicatives (HTTPRoute) s'attachent au listener "https".

locals {
  tls_secret  = "${var.name}-tls"
  issuer_kind = var.tls_mode == "letsencrypt" ? "Issuer" : "ClusterIssuer"
  issuer_name = var.tls_mode == "letsencrypt" ? "${var.name}-letsencrypt" : var.cluster_issuer
  acme_server = (var.letsencrypt_staging
    ? "https://acme-staging-v02.api.letsencrypt.org/directory"
  : "https://acme-v02.api.letsencrypt.org/directory")
}

# Émetteur Let's Encrypt propre à cette Gateway (validation HTTP-01 sur le listener "http").
resource "kubernetes_manifest" "letsencrypt_issuer" {
  count = var.tls_mode == "letsencrypt" ? 1 : 0

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Issuer"
    metadata = {
      name      = local.issuer_name
      namespace = var.namespace
    }
    spec = {
      acme = {
        server              = local.acme_server
        email               = var.letsencrypt_email
        privateKeySecretRef = { name = "${local.issuer_name}-account" }
        solvers = [{
          http01 = {
            gatewayHTTPRoute = {
              parentRefs = [{
                name        = var.name
                namespace   = var.namespace
                kind        = "Gateway"
                sectionName = "http"
              }]
            }
          }
        }]
      }
    }
  }

  lifecycle {
    precondition {
      condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.letsencrypt_email))
      error_message = "letsencrypt_email doit être une adresse e-mail valide."
    }
  }
}

resource "kubernetes_manifest" "certificate" {
  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Certificate"
    metadata = {
      name      = var.name
      namespace = var.namespace
    }
    spec = {
      secretName  = local.tls_secret
      dnsNames    = [var.hostname]
      duration    = "2160h" # 90 jours
      renewBefore = "720h"  # renouvelé 30 jours avant la fin
      privateKey = {
        algorithm      = "ECDSA"
        size           = 256
        rotationPolicy = "Always"
      }
      issuerRef = {
        group = "cert-manager.io"
        kind  = local.issuer_kind
        name  = local.issuer_name
      }
    }
  }

  depends_on = [kubernetes_manifest.letsencrypt_issuer]
}

resource "kubernetes_manifest" "gateway" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "Gateway"
    metadata = {
      name      = var.name
      namespace = var.namespace
    }
    spec = {
      gatewayClassName = var.gateway_class
      listeners = [
        {
          name          = "http"
          protocol      = "HTTP"
          port          = var.http_port
          hostname      = var.hostname
          allowedRoutes = { namespaces = { from = "Same" } }
        },
        {
          name     = "https"
          protocol = "HTTPS"
          port     = var.https_port
          hostname = var.hostname
          tls = {
            mode            = "Terminate"
            certificateRefs = [{ kind = "Secret", name = local.tls_secret }]
          }
          allowedRoutes = { namespaces = { from = "Same" } }
        },
      ]
    }
  }
}

# Tout le trafic HTTP est redirigé vers HTTPS (sauf le défi ACME, plus précis).
resource "kubernetes_manifest" "redirect_to_https" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "${var.name}-redirect-https"
      namespace = var.namespace
    }
    spec = {
      parentRefs = [{ name = var.name, sectionName = "http" }]
      hostnames  = [var.hostname]
      rules = [{
        filters = [{
          type = "RequestRedirect"
          requestRedirect = {
            scheme     = "https"
            statusCode = 301
          }
        }]
      }]
    }
  }

  depends_on = [kubernetes_manifest.gateway]
}
