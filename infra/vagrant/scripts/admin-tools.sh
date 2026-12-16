#!/usr/bin/env bash
# Installe les outils de la VM admin : Ansible, Terraform, kubectl, Helm.
# Les versions sont fixées pour que tout le groupe ait le même résultat.
set -euo pipefail

ANSIBLE_VERSION="15.1.0"      # paquet "ansible" (ansible-core 2.22)
TERRAFORM_VERSION="1.17.3"
KUBERNETES_MINOR="v1.37"
HELM_VERSION="v4.3.3"

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q python3-venv python3-pip git make jq unzip curl gnupg ca-certificates sshpass

# --- Ansible (environnement Python isolé) ---------------------------------
if [ ! -x /opt/ansible/bin/ansible-playbook ]; then
  python3 -m venv /opt/ansible
  /opt/ansible/bin/pip install -q "ansible==${ANSIBLE_VERSION}" ansible-lint
fi
ln -sf /opt/ansible/bin/ansible* /usr/local/bin/

# --- Terraform (dépôt officiel HashiCorp) ---------------------------------
if ! terraform version 2>/dev/null | grep -q "${TERRAFORM_VERSION}"; then
  curl -fsSLo /tmp/tf.zip "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_$(dpkg --print-architecture).zip"
  unzip -oq /tmp/tf.zip -d /usr/local/bin/ terraform
fi

# --- kubectl (dépôt officiel pkgs.k8s.io) ---------------------------------
install -d -m 755 /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${KUBERNETES_MINOR}/deb/Release.key" \
  | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] https://pkgs.k8s.io/core:/stable:/${KUBERNETES_MINOR}/deb/ /" \
  > /etc/apt/sources.list.d/kubernetes.list
apt-get update -q && apt-get install -y -q kubectl

# --- Helm -------------------------------------------------------------------
if ! helm version 2>/dev/null | grep -q "${HELM_VERSION}"; then
  arch="$(dpkg --print-architecture)"
  curl -fsSL "https://get.helm.sh/helm-${HELM_VERSION}-linux-${arch}.tar.gz" | tar -xz -C /tmp
  install /tmp/linux-"${arch}"/helm /usr/local/bin/helm
fi

# --- SSH vers les nœuds du lab --------------------------------------------
chmod 600 /home/vagrant/.ssh/id_lab
cat > /home/vagrant/.ssh/config <<'SSH'
Host k8s-* 192.168.56.*
  User vagrant
  IdentityFile ~/.ssh/id_lab
  StrictHostKeyChecking accept-new
SSH
chown vagrant:vagrant /home/vagrant/.ssh/config
grep -q 'KUBECONFIG' /home/vagrant/.bashrc || cat >> /home/vagrant/.bashrc <<'RC'
export KUBECONFIG=/collector/infra/.kube/lab.conf
alias k=kubectl
cd /collector/infra
RC

echo "VM admin prête : vagrant ssh admin, puis 'make cluster' et 'make deploy'."
