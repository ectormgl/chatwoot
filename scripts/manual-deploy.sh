#!/bin/bash
# Manual build and deploy script (run on VPS)

set -e

echo "=== Chatwoot Manual Build & Deploy ==="
echo ""

# Check Docker
if ! command -v docker &> /dev/null; then
  echo "❌ Docker not installed"
  exit 1
fi

echo "✓ Docker installed: $(docker --version)"

# Build image
echo ""
echo "Building Docker image..."
cd /opt/chatwoot

docker build -f docker/Dockerfile -t chatwoot-custom:latest .

if [ $? -eq 0 ]; then
  echo "✓ Docker image built successfully"
  IMAGE_ID=$(docker images chatwoot-custom:latest --format "{{.ID}}" | cut -c1-12)
  echo "  Image ID: $IMAGE_ID"
else
  echo "❌ Docker build failed"
  exit 1
fi

# Tag for Docker Hub
DOCKER_USER=${DOCKER_USER:-rogeriojmb}
docker tag chatwoot-custom:latest $DOCKER_USER/chatwoot-custom:latest
docker tag chatwoot-custom:latest $DOCKER_USER/chatwoot-custom:$(git rev-parse --short HEAD 2>/dev/null || echo "latest")

# Push to Docker Hub
echo ""
echo "Pushing to Docker Hub ($DOCKER_USER/chatwoot-custom:latest)..."

if docker push $DOCKER_USER/chatwoot-custom:latest; then
  echo "✓ Image pushed to Docker Hub"
else
  echo "❌ Docker Hub push failed"
  echo "   Verify: docker login with correct credentials"
  exit 1
fi

# Deploy with docker-compose
echo ""
echo "Deploying with docker-compose..."

docker-compose -f docker-compose.deploy.yaml pull
docker-compose -f docker-compose.deploy.yaml up -d

# Wait for containers
echo "Waiting for containers to start..."
sleep 10

# Run migrations
echo "Running database migrations..."
docker-compose -f docker-compose.deploy.yaml exec -T rails bundle exec rails db:migrate

echo ""
echo "✓ Deployment complete!"
echo ""
echo "=== Container Status ==="
docker ps --filter "name=chatwoot" --format "table {{.Names}}\t{{.Status}}"
echo ""
echo "Access app at: http://$(hostname -I | awk '{print $1}'):3000"
