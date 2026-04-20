#!/bin/bash
# Diagnostic script to verify SSH setup on VPS

VPS_HOST=${1:-$DEPLOY_HOST}
VPS_USER=${2:-root}

if [ -z "$VPS_HOST" ]; then
  echo "Usage: $0 <VPS_IP> [VPS_USER]"
  exit 1
fi

echo "=== Verifying SSH setup for $VPS_USER@$VPS_HOST ==="
echo ""

# Check local key
if [ ! -f ~/.ssh/github_deploy ]; then
  echo "❌ Local SSH key NOT found at ~/.ssh/github_deploy"
  echo "   Generate it with: ssh-keygen -t rsa -b 4096 -f ~/.ssh/github_deploy -N ''"
  exit 1
fi

echo "✓ Local SSH key exists"
echo "  Public key: $(cat ~/.ssh/github_deploy.pub | cut -d' ' -f3)"
echo ""

# Test SSH connection
echo "Testing SSH connection..."
ssh -o ConnectTimeout=5 -i ~/.ssh/github_deploy $VPS_USER@$VPS_HOST "echo ✓ SSH connection successful" 2>&1

if [ $? -eq 0 ]; then
  echo ""
  echo "=== SSH Configuration on VPS ==="

  ssh -i ~/.ssh/github_deploy $VPS_USER@$VPS_HOST << 'REMOTE_EOF'
    echo "Checking authorized_keys..."
    if [ -f ~/.ssh/authorized_keys ]; then
      echo "✓ authorized_keys exists"
      echo "  Permissions: $(ls -l ~/.ssh/authorized_keys | awk '{print $1}')"
      echo "  Keys count: $(wc -l < ~/.ssh/authorized_keys)"
    else
      echo "❌ authorized_keys NOT found"
    fi

    echo ""
    echo "Checking SSH directory..."
    ls -la ~/.ssh/ | grep -E "^d|authorized_keys"
REMOTE_EOF
else
  echo ""
  echo "❌ SSH connection FAILED"
  echo ""
  echo "Next steps:"
  echo "1. Verify DEPLOY_HOST is correct: $VPS_HOST"
  echo "2. Verify DEPLOY_USER is correct: $VPS_USER"
  echo "3. Manually add public key to VPS:"
  echo "   cat ~/.ssh/github_deploy.pub | ssh $VPS_USER@$VPS_HOST 'cat >> ~/.ssh/authorized_keys'"
  echo "4. Then verify permissions:"
  echo "   ssh $VPS_USER@$VPS_HOST 'chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys'"
fi
