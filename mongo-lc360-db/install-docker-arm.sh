#!/bin/bash
 
set -e
 
echo "📦 Updating system packages..."
sudo apt update && sudo apt upgrade -y
 
echo "📁 Installing prerequisites..."
sudo apt install -y ca-certificates curl gnupg lsb-release
 
echo "🔐 Adding Docker GPG key..."
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
 
echo "📂 Adding Docker APT repository..."
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
 
echo "🔄 Updating APT cache and installing Docker Engine..."
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io
 
echo "✅ Docker installed successfully!"
 
echo "🔄 Installing Docker Compose plugin (v2) for ARM..."
mkdir -p ~/.docker/cli-plugins
curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-aarch64 \
  -o ~/.docker/cli-plugins/docker-compose
chmod +x ~/.docker/cli-plugins/docker-compose
 
echo "🔧 Adding user to docker group (optional)..."
sudo usermod -aG docker $USER
 
echo "🔁 Refreshing group (run new shell or logout/login to apply)..."
newgrp docker || echo "ℹ️ You may need to re-login for docker group changes to apply."
 
echo "🧪 Verifying installation..."
docker --version
docker compose version
 
echo "✅ All done! You can now use 'docker' and 'docker compose' commands."
