# #!/bin/bash

# Define password
GITLAB_ROOT_PASSWORD="MySecretPassword123"

# Update system
echo "Updating system..."
sudo apt update && sudo apt upgrade -y

# === Check dependencies ===
echo "🔍 Checking dependencies..."
for pkg in git curl openssl; do
	if ! command -v "$pkg" >/dev/null 2>&1; then
		echo "🔧 Installing $pkg..."
		sudo apt-get update && sudo apt-get install -y "$pkg"
	else
		echo "$pkg is already installed."
	fi
done

# Install dependencies
echo "Installing dependencies..."
sudo apt install -y openssh-server ca-certificates tzdata perl

# === Installing kubectl ===
if ! command -v kubectl >/dev/null 2>&1; then
	echo "-------- 🔧 Installing kubectl... --------"
	curl -LO "https://dl.k8s.io/release/$(curl -sL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
	sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
	rm kubectl
else
	echo "kubectl is already installed."
fi

# === Installing Docker ===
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

# Install Docker components
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

## Configure Docker permissions
sudo groupadd docker 2>/dev/null
sudo usermod -aG docker $USER
sudo systemctl enable docker
sudo systemctl start docker

# Verify Docker installation
if ! sudo docker run --rm hello-world >/dev/null 2>&1; then
	echo "Docker installation failed !"
	exit 1
fi

# === Installing k3d ===
if ! command -v k3d >/dev/null 2>&1; then
	echo "-------- 🔧 Installing k3d... ---------"
	curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
else
	echo "k3d is already installed."
fi

# Create cluster k3d
if sudo k3d cluster list | grep -q "my-cluster"; then
	echo "Cluster 'my-cluster' already exists. Skipping creation."
else
	echo "🚀 Creating k3d cluster..."
	sudo k3d cluster create my-cluster \
	--servers 1 \
	--agents 1 \
	--k3s-arg "--disable=traefik@server:0" \
	--k3s-arg "--disable=servicelb@server:0"
fi

# === Create namespaces ===
echo "📂 Create namespaces..."
for ns in argocd dev gitlab; do
	sudo kubectl create namespace "$ns" || echo "Namespace $ns existing (skipping)"
done

# === Install GitLab ===
echo "-------- 🔧 Installing GitLab... --------"
# Add GitLab repository
echo "Adding GitLab repository..."
curl https://packages.gitlab.com/install/repositories/gitlab/gitlab-ce/script.deb.sh | sudo bash

# Set external URL
echo "Installing GitLab CE..."
sudo EXTERNAL_URL="http://127.0.0.1" apt install -y gitlab-ce

# Reconfigure GitLab
echo "Reconfiguring GitLab..."
sudo gitlab-ctl reconfigure
while true; do
	# Check if GitLab services are running
	UNRUNNING_SERVICES=$(sudo gitlab-ctl status | grep -v "run" | wc -l)
	# If all services are running, break the loop
	if [ "$UNRUNNING_SERVICES" -eq 0 ]; then
		break
	fi
	# If not, wait and check again
	echo "GitLab services are not ready yet. Waiting..."
	sleep 5
done
echo "GitLab services are up and running!"

# Set root password
echo "Setting GitLab root password..."
sudo gitlab-rails runner "
user = User.find_by(username: 'root')
user.password = '$GITLAB_ROOT_PASSWORD'
user.password_confirmation = '$GITLAB_ROOT_PASSWORD'
user.save!
user.update!(password_automatically_set: false)
"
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

# === Port-forward Argo CD ===
echo "🔄 Starting port-forward..."
sudo kubectl port-forward svc/argocd-server -n argocd 42420:443 &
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

# Create Gitlab TOKEN
# From https://docs.gitlab.com/ee/user/profile/personal_access_tokens.html
echo "Creating GitLab personal access token..."
GITLAB_TOKEN=$(sudo gitlab-rails runner "
	user = User.find_by(username: 'root')
	token = user.personal_access_tokens.create!(
		name: '42Iot-Token',
		scopes: [:api],
		expires_at: 1.year.from_now
	)
	token.set_token('$(openssl rand -base64 16 | tr -dc 'A-Za-z0-9')')
	token.save!
	puts token.token
" 2>/dev/null | tail -n 1)
if [ -z "$GITLAB_TOKEN" ]; then
	echo "Failed to create GitLab personal access token."
	exit 1
fi
echo "GitLab personal access token created: $GITLAB_TOKEN"

# Create GitLab repository
# From https://docs.gitlab.com/api/settings/projects.html#create-a-project
echo "Creating GitLab project 'my-argo-repo'..."
sudo gitlab-rails runner "
root = User.find_by(username: 'root')
namespace = root.namespace
organization = namespace.organization if namespace.respond_to?(:organization)
if Project.exists?(path: 'my-argo-repo', namespace_id: namespace.id)
	puts 'Project my-argo-repo already exists. Skipping creation.'
else
	project = Project.create!(
		name: 'my-argo-repo',
		path: 'my-argo-repo',
		namespace: namespace,
		creator: root,
		visibility_level: Gitlab::VisibilityLevel::PUBLIC,
		organization: organization
	)
	project.create_repository
	project.save!
	puts 'Project my-argo-repo created successfully.'
end
" > /dev/null 2>&1

# Check runner state
if [ $? -ne 0 ]; then
	echo "GitLab project creation failed."
	echo "Please check if GitLab is running and accessible."
	echo "Create a project manually if needed."
else
	echo "GitLab project 'my-argo-repo' created successfully."

	# Push the manifests to GitLab
	echo "Pushing manifests to GitLab..."
	git clone http://127.0.0.1/root/my-argo-repo.git
	cd my-argo-repo
	cp -r ../confs/* .
	git add .
	git commit -m "Add ArgoCD application manifest and argocd app"
	git config user.name "root"
	git config user.password "$GITLAB_TOKEN"
	git push http://root:$GITLAB_TOKEN@127.0.0.1/root/my-argo-repo.git HEAD:master
	cd ..
	rm -rf my-argo-repo
	echo "Files pushed to GitLab repository successfully."
fi

# === Configure ArgoCD ===
echo "Configuring ArgoCD..."
sudo argocd login 127.0.0.1:42420 --username admin --password "$ARGOCD_PWD" --insecure

# Add GitLab local to ArgoCD
echo "Adding GitLab repository to ArgoCD..."
sudo argocd repo add http://10.0.2.15/root/my-argo-repo.git --username root --password "$GITLAB_TOKEN"
sudo argocd app create -f confs/argocd-app.yml

# === Cleanup handler ===
trap "kill $PORTFORWARD_PID 2>/dev/null" EXIT

echo "=== Installation complete ==="
echo "✅ GitLab installed and ready!"
echo "🌐 URL: http://127.0.0.1"
echo "🌐 Git repo : http://127.0.0.1/root/my-argo-repo.git"
echo "👤 Login: root"
echo "🔑 Password: $GITLAB_ROOT_PASSWORD"
echo "🔑 GitLab Token: $GITLAB_TOKEN"
echo ""
echo "✅ ArgoCD installed and ready!"
echo "🌐 URL: https://127.0.0.1:42420"
echo "👤 Login: admin"
echo "🔑 Password: $ARGOCD_PWD"
echo ""
echo "Press Ctrl+C to stop port-forwarding"

wait $PORTFORWARD_PID