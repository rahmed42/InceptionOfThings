#!/bin/sh

sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y curl

# Install K3s server without specifying a token (it will generate one automatically)
curl -sfL https://get.k3s.io | sh -s - server \
  --flannel-iface=eth1 \
  --write-kubeconfig-mode 644 \
  --node-ip=192.168.56.110

# Wait for the server to be fully initialized and for the token to be generated
echo "Waiting for K3s server to initialize..."
sleep 15

# Copy the token to the shared /vagrant directory
if [ -f /var/lib/rancher/k3s/server/node-token ]; then
  sudo cp /var/lib/rancher/k3s/server/node-token /vagrant/node-token
  echo "K3s token copied to /vagrant/node-token"
else
  echo "Error: K3s token file not found at expected location"
  exit 1
fi