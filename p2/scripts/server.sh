#!/bin/sh

# Update system packages
sudo apt-get update
sudo apt-get install -y curl

# Install K3s server
curl -sfL https://get.k3s.io | sh -s - server \
  --flannel-iface=eth1 \
  --write-kubeconfig-mode 644 \
  --node-ip=192.168.56.110 \
  --bind-address=192.168.56.110

# Wait for K3s to be ready
echo "Waiting for K3s server to initialize..."
sleep 15

# Create target directory if it doesn't exist
mkdir -p /home/vagrant/k3s-apps/

# Copy manifests
cp /vagrant/confs/*.yml /home/vagrant/k3s-apps/

# Debug: List files to check if they’re copied
echo "Files in /home/vagrant/k3s-apps/:"
ls -l /home/vagrant/k3s-apps/

# Apply manifests
sudo kubectl apply -f /home/vagrant/k3s-apps/
sudo kubectl apply -f /home/vagrant/k3s-apps/ingress.yml

# Check if services and deployments are running
sudo kubectl get nodes
sudo kubectl get pods
sudo kubectl get services

echo "K3s server and apps are ready!"
