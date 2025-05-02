#!/bin/sh

sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y curl

# Wait for token file to exist in shared folder
while [ ! -f /vagrant/node-token ]; do
  echo "Waiting for K3s token file from server..."
  sleep 5
done

# Read the token from the shared file
K3S_TOKEN=$(cat /vagrant/node-token)

# Install K3s agent with the token
curl -sfL https://get.k3s.io | K3S_TOKEN="$K3S_TOKEN" sh -s agent \
  --server https://192.168.56.110:6443 \
  --node-ip=192.168.56.111

echo "K3s agent started with token from server."