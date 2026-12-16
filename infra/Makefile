# Commandes de l'infra Collector. À lancer dans infra/ (sur la VM admin pour le lab).
#   make help
ENV ?= lab
INVENTORY := ansible/inventories/$(ENV)/hosts.yml
TF_DIR := terraform/envs/$(ENV)
# Le dossier partagé VMware est souvent en écriture pour tous : Ansible ignore
# alors ansible.cfg, sauf si on le donne explicitement.
export ANSIBLE_CONFIG := $(CURDIR)/ansible/ansible.cfg
export KUBECONFIG := $(CURDIR)/.kube/$(ENV).conf

.PHONY: help vms collections bootstrap-vps cluster deploy all status scan lint destroy-app reset-cluster

help: ## Affiche cette aide
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  make %-14s %s\n", $$1, $$2}'
	@echo "  Variable ENV=lab (défaut) ou ENV=vps"

vms: ## (sur votre PC) Crée les 4 VMs avec Vagrant + VMware
	cd vagrant && vagrant up --provider=vmware_desktop

collections:
	cd ansible && ansible-galaxy collection install -r requirements.yml

bootstrap-vps: collections ## (VPS, une fois) Crée l'utilisateur deploy depuis root
	cd ansible && ansible-playbook -i inventories/vps/hosts.yml bootstrap-vps.yml

cluster: collections ## Installe Kubernetes + la plateforme avec Ansible
	cd ansible && ansible-playbook -i inventories/$(ENV)/hosts.yml site.yml

deploy: ## Déploie l'application Collector avec Terraform
	terraform -chdir=$(TF_DIR) init -input=false
	terraform -chdir=$(TF_DIR) apply

all: cluster deploy ## Cluster + application, en une commande

status: ## État du cluster et de l'application
	kubectl get nodes -o wide
	kubectl get pods -A -o wide
	kubectl -n collector get gateway,httproute,certificate,hpa

scan: collections ## Scan CIS (kube-bench) de chaque nœud -> reports/
	cd ansible && ansible-playbook -i inventories/$(ENV)/hosts.yml security-scan.yml

lint: collections ## Contrôle le code IaC (ansible-lint, terraform fmt/validate)
	cd ansible && ansible-lint
	terraform fmt -check -recursive terraform
	for e in lab vps; do terraform -chdir=terraform/envs/$$e init -backend=false -input=false >/dev/null && terraform -chdir=terraform/envs/$$e validate; done

destroy-app: ## Supprime l'application (le cluster reste)
	terraform -chdir=$(TF_DIR) destroy

reset-cluster: collections ## DÉTRUIT le cluster (ajoutez CONFIRM=yes)
	cd ansible && ansible-playbook -i inventories/$(ENV)/hosts.yml reset.yml -e confirm_reset=$(CONFIRM)
