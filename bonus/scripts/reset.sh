#!/bin/bash
echo "=== Full Clean ==="

# Delete ArgoCD
echo "🧹 Deleting ArgoCD installation..."
if command -v kubectl >/dev/null 2>&1; then
	if kubectl version --request-timeout=5s >/dev/null 2>&1; then
		kubectl delete -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml 2>/dev/null
		kubectl delete namespace argocd dev 2>/dev/null
	fi
fi
sudo rm -f /usr/local/bin/argocd

# Delete GitLab resources
echo "🧹 Deleting GitLab installation..."
if command -v kubectl >/dev/null 2>&1 && kubectl version --request-timeout=5s >/dev/null 2>&1; then
	kubectl get namespace gitlab >/dev/null 2>&1 && kubectl delete -n gitlab -f https://raw.githubusercontent.com/helm/charts/master/stable/gitlab/templates/ || true
	kubectl get namespace gitlab >/dev/null 2>&1 && kubectl delete pvc -n gitlab --all || true
	kubectl get pv >/dev/null 2>&1 && kubectl delete pv --all || true
	kubectl get namespace gitlab >/dev/null 2>&1 && kubectl delete namespace gitlab --wait || true
	sudo gitlab-ctl stop
fi

# Delete kubectl
echo "🧹 Deleting kubectl..."
if [ -f /usr/local/bin/kubectl ]; then
	sudo rm -f /usr/local/bin/kubectl
fi

# Delete k3d cluster and binaries
echo "🧹 Deleting k3d cluster..."
if command -v k3d >/dev/null 2>&1; then
	sudo k3d cluster delete my-cluster 2>/dev/null
	sudo rm -f /usr/local/bin/k3d
fi

# Delete Docker and configurations
if dpkg -l | grep -q docker; then
	sudo apt-get purge -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
sudo rm -rf /etc/apt/keyrings/docker.gpg /etc/apt/sources.list.d/docker.list
sudo groupdel docker 2>/dev/null

# Final cleanup
sudo apt-get autoremove -y
sudo apt-get clean
sudo rm -rf ~/.kube /var/lib/docker /var/log/gitlab
sudo rm -rf /etc/apt/keyrings/docker.gpg 

echo "=== End of Cleaning ==="