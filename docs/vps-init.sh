#!/bin/bash

# ============================================================================
# CHATWOOT DIGITALOCEAN VPS INITIALIZATION SCRIPT
# ============================================================================
# Usage: ssh root@YOUR_VPS_IP && bash vps-init.sh
# This script installs Docker and sets up the project directory
# ============================================================================

set -e

echo "========================================="
echo "Chatwoot VPS Initialization"
echo "========================================="

# Update system
echo "▶ Updating system packages..."
apt update && apt upgrade -y
apt install -y curl wget git nano htop

# Install Docker
echo "▶ Installing Docker..."
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

apt update
apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Verify Docker
docker --version

# Create project directory
echo "▶ Creating project directory..."
mkdir -p /opt/chatwoot
cd /opt/chatwoot

# Clone repository
echo "▶ Cloning Chatwoot repository..."
git clone -b stage https://github.com/YOUR_USERNAME/chatwoot.git . || {
  echo "ERROR: Please update YOUR_USERNAME in this script"
  exit 1
}

# Create .env template
echo "▶ Creating .env template..."
if [ ! -f .env ]; then
  cat > .env << 'ENVFILE'
# Docker Hub
DOCKER_USER=your_dockerhub_username

# Security
SECRET_KEY_BASE=replace_with_openssl_rand_hex_64
RAILS_ENV=production
NODE_ENV=production

# Database
POSTGRES_USERNAME=postgres
POSTGRES_PASSWORD=replace_with_strong_password

# Redis
REDIS_PASSWORD=replace_with_strong_password

# Application
FRONTEND_URL=http://YOUR_VPS_IP:3000

# Google OAuth
GOOGLE_OAUTH_CLIENT_ID=your_client_id
GOOGLE_OAUTH_CLIENT_SECRET=your_client_secret
ENVFILE
  
  echo "✓ Created .env template"
  echo ""
  echo "⚠️  IMPORTANT: Edit .env and fill in all values:"
  echo "    nano /opt/chatwoot/.env"
  echo ""
else
  echo "✓ .env already exists"
fi

echo ""
echo "========================================="
echo "✅ VPS Setup Complete!"
echo "========================================="
echo ""
echo "Next steps:"
echo "1. Edit .env file:"
echo "   nano /opt/chatwoot/.env"
echo ""
echo "2. Log into Docker Hub:"
echo "   docker login"
echo ""
echo "3. Pull and start containers:"
echo "   cd /opt/chatwoot"
echo "   docker-compose -f docker-compose.deploy.yaml pull"
echo "   docker-compose -f docker-compose.deploy.yaml up -d"
echo ""
echo "4. Verify it's running:"
echo "   docker ps"
echo "   docker-compose -f docker-compose.deploy.yaml logs rails | grep 'Listening'"
echo ""
echo "5. Access app at: http://YOUR_VPS_IP:3000"
echo ""
