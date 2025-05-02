#!/bin/bash

# === Check dependencies ===
echo "Checking dependencies..."
for pkg in curl git; do
  if ! command -v "$pkg" >/dev/null 2>&1; then
    echo "Installing $pkg..."
    sudo apt-get update && sudo apt-get install -y "$pkg"
  fi
done

# === Installation Docker ===
echo "Installing Docker properly..."
sudo apt-get remove -y docker docker-engine docker.io containerd runc 2>/dev/null
sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg

# Add Docker's official GPG key
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# Set up the repository
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Configure Docker
sudo groupadd docker 2>/dev/null
sudo usermod -aG docker $USER
sudo systemctl enable docker
sudo systemctl start docker

# Verify Docker installation
if ! sudo docker run --rm hello-world >/dev/null 2>&1; then
  echo "Docker installation failed!"
  exit 1
fi

# === Install k3d ===
echo "Installing k3d..."
curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash

# === Create cluster ===
echo "Creating k3d cluster..."
k3d cluster create my-cluster --servers 1 --agents 1

# === Install kubectl ===
echo "Installing kubectl..."
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/

# === Setup ArgoCD ===
echo "Setting up ArgoCD..."
kubectl create namespace argocd
kubectl create namespace dev
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo "Waiting 30s for ArgoCD to start..."
sleep 30

# === Port-forward ===
echo "Starting port-forward..."
kubectl port-forward svc/argocd-server -n argocd 8080:443 &
PORTFORWARD_PID=$!
sleep 5

# === Get credentials ===
ARGOCD_PWD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)

# === Install ArgoCD CLI ===
echo "Installing ArgoCD CLI..."
curl -sSL -o argocd-linux-amd64 https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
chmod +x argocd-linux-amd64
sudo mv argocd-linux-amd64 /usr/local/bin/argocd

# === Configure ArgoCD ===
argocd login localhost:8080 --username admin --password "$ARGOCD_PWD" --insecure
argocd repo add https://github.com/oli42/ochichep_iot.git
argocd app create -f https://raw.githubusercontent.com/oli42/ochichep_iot/master/argocd-app.yml

# === Cleanup handler ===
trap "kill $PORTFORWARD_PID 2>/dev/null" EXIT

echo "=== Installation complete ==="
echo "Access ArgoCD at: https://localhost:8080"
echo "Username: admin"
echo "Password: $ARGOCD_PWD"
echo ""
echo "Press Ctrl+C to stop port-forwarding"

wait $PORTFORWARD_PID