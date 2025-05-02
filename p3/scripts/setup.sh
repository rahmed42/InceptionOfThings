#!/bin/bash

# === Check dependencies ===
echo "🔍 Checking dependencies..."
for pkg in git curl; do
	if ! command -v "$pkg" >/dev/null 2>&1; then
		echo "🔧 Installing $pkg..."
		sudo apt-get update && sudo apt-get install -y "$pkg"
	else
		echo "$pkg is already installed."
	fi
done

# === Installation Docker ===
if ! command -v docker >/dev/null 2>&1; then
	echo "-------- 🔧 Installing Docker... --------" 
	sudo apt-get remove -y docker docker-engine docker.io containerd runc 2>/dev/null
	sudo apt-get update
	sudo apt-get install -y ca-certificates curl gnupg
else
	echo "Docker is already installed."
fi

# Add Docker's official GPG key
sudo mkdir -p /etc/apt/keyrings
sudo rm -f /etc/apt/keyrings/docker.gpg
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
if ! command -v k3d >/dev/null 2>&1; then
	echo "-------- 🔧 Installing k3d... ---------"
	curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
else
	echo "k3d is already installed."
fi

# === Create cluster ===
if sudo k3d cluster list | grep -q "my-cluster"; then
	echo "Cluster 'my-cluster' already exists. Skipping creation."
else
	echo "🚀 Creating k3d cluster..."
	sudo k3d cluster create my-cluster \
	--servers 1 \
	--agents 1 \
	-p "8888:8888@loadbalancer"
fi

# === Install kubectl ===
echo "-------- 🔧 Installing kubectl... ---------"
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo chmod +x kubectl
sudo mv kubectl /usr/local/bin/

# === Create namespaces ===
echo "📂 Create namespaces..."
for ns in argocd dev; do
	sudo kubectl create namespace "$ns" || echo "Namespace $ns existing (skipping)"
done

# === Setup ArgoCD ===
# Install ArgoCD
echo " -------- 🔧 Installing ArgoCD... --------"
sudo kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
sleep 5

# Wait for ArgoCD pods to be ready
echo "Waiting for ArgoCD pods to be ready..."
PREVIOUS_PODS_NOT_RUNNING=0
while true; do
	PODS_NOT_RUNNING=$(sudo kubectl get pods -n argocd | grep -v "Running" | grep -v "NAME" | wc -l)
	if [ "$PODS_NOT_RUNNING" -gt 0 ]; then
		if [ "$PODS_NOT_RUNNING" -ne "$PREVIOUS_PODS_NOT_RUNNING" ]; then
			echo "$PODS_NOT_RUNNING ArgoCD pods are not ready yet. Waiting..."
			PREVIOUS_PODS_NOT_RUNNING=$PODS_NOT_RUNNING
		fi
		sleep 1
	else
		break
	fi
done
echo "ArgoCD pods are ready!"

# === Port-forward ===
echo "Starting port-forward..."
sudo kubectl port-forward svc/argocd-server -n argocd 8080:443 &
PORTFORWARD_PID=$!
sleep 5

# === Get credentials ===
echo "🔑 Getting ArgoCD credentials..."
ARGOCD_PWD=$(sudo kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)

# === Install ArgoCD CLI ===
if ! command -v argocd >/dev/null 2>&1; then
	echo "🔧 Installing ArgoCD CLI..."
	curl -sSL -o argocd-linux-amd64 https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
	sudo chmod +x argocd-linux-amd64
	sudo mv argocd-linux-amd64 /usr/local/bin/argocd
else
	echo "ArgoCD CLI is already installed."
fi

# === Configure ArgoCD ===
sudo argocd login localhost:8080 --username admin --password "$ARGOCD_PWD" --insecure
sudo argocd repo add https://github.com/oli42/ochichep_iot.git
sudo argocd app create -f https://raw.githubusercontent.com/oli42/ochichep_iot/master/argocd-app.yml

# === Cleanup handler ===
trap "kill $PORTFORWARD_PID 2>/dev/null" EXIT

echo "=== Installation complete ==="
echo "Access ArgoCD at: https://localhost:8080"
echo "Username: admin"
echo "Password: $ARGOCD_PWD"
echo ""
echo "Press Ctrl+C to stop port-forwarding"

wait $PORTFORWARD_PID