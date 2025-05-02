#!/bin/bash
echo "=== Nettoyage complet ==="

# Cluster k3d et binaire
k3d cluster delete my-cluster 2>/dev/null
sudo rm -f /usr/local/bin/k3d

# ArgoCD
kubectl delete -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml 2>/dev/null
kubectl delete namespace argocd dev 2>/dev/null

# kubectl
sudo rm -f /usr/local/bin/kubectl
sudo rm -f /usr/local/bin/argocd

# Docker
sudo apt-get purge -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo rm -rf /etc/apt/keyrings/docker.gpg
sudo rm -rf /etc/apt/sources.list.d/docker.list
sudo groupdel docker 2>/dev/null

# Nettoyage final
sudo apt-get autoremove -y
sudo apt-get clean
sudo rm -rf ~/.kube /var/lib/docker ~/.cache/helm

echo "=== Nettoyage terminé ==="