#!/usr/bin/env bash
# Approuve les CSR "kubelet-serving" en attente, SEULEMENT pour les nœuds donnés.
# Usage : approve-kubelet-csr.sh nœud1 nœud2 ...
# Sortie : "approuvé : <csr>" pour chaque approbation, sinon "aucune demande en attente".
set -euo pipefail
pending=0
for node in "$@"; do
  for name in $(kubectl get csr -o json | jq -r --arg u "system:node:${node}" '.items[]
      | select(.spec.signerName == "kubernetes.io/kubelet-serving" and .spec.username == $u)
      | select((.status.conditions // []) | length == 0) | .metadata.name'); do
    kubectl certificate approve "${name}" >/dev/null
    echo "approuvé : ${name} (${node})"
    pending=$((pending + 1))
  done
done
if [ "${pending}" -eq 0 ]; then
  echo "aucune demande en attente"
fi
