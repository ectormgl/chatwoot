# Complete Deployment Guide: Chatwoot on DigitalOcean VPS with GitHub CI/CD

## Table of Contents
1. [Prerequisites](#prerequisites)
2. [DigitalOcean VPS Setup](#digitalocean-vps-setup)
3. [Docker & Docker Compose](#docker--docker-compose)
4. [GitHub Actions CI/CD](#github-actions-cicd)
5. [First Deployment](#first-deployment)
6. [Ongoing Deployments](#ongoing-deployments)
7. [Monitoring & Troubleshooting](#monitoring--troubleshooting)

---

## Prerequisites

You need:
- DigitalOcean account with a VPS (Ubuntu 22.04 LTS recommended, 4GB+ RAM)
- GitHub repository with your Chatwoot code (branch: `stage`)
- Docker Hub account (free tier OK)
- Domain name (optional, for SSL)

---

## DigitalOcean VPS Setup

### Step 1 — Create VPS on DigitalOcean

1. Log into [DigitalOcean](https://cloud.digitalocean.com)
2. **Create → Droplets**
   - Image: **Ubuntu 22.04 LTS**
   - Size: **4GB / 2 CPU** (minimum for Chatwoot)
   - Region: Choose closest to you
   - Auth: Add your SSH key
3. Click **Create Droplet**
4. Note the IP address (e.g., `192.168.1.10`)

### Step 2 — Initial VPS Configuration

SSH into your VPS:

```bash
ssh root@YOUR_VPS_IP
```

Update system:

```bash
apt update && apt upgrade -y
apt install -y curl wget git nano
```

Create non-root user (optional but recommended):

```bash
useradd -m -s /bin/bash chatwoot
usermod -aG sudo chatwoot
su - chatwoot
```

---

## Docker & Docker Compose

### Step 3 — Install Docker

```bash
# Add Docker's official GPG key
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# Add Docker repository
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Add current user to docker group (so you don't need sudo)
sudo usermod -aG docker $USER
newgrp docker

# Verify
docker --version
```

### Step 4 — Create project directory

```bash
mkdir -p /opt/chatwoot
cd /opt/chatwoot
```

---

## GitHub Actions CI/CD

### Step 5 — Docker Hub Setup

1. Go to [Docker Hub](https://hub.docker.com)
2. Sign up / log in
3. Click **Create Repository**
   - Name: `chatwoot-custom`
   - Visibility: **Private**
4. Go to **Account Settings → Security → Access Tokens**
5. Click **Generate New Token**
   - Description: `GitHub Actions`
   - Permissions: Read & Write
   - Copy the token

### Step 6 — GitHub Secrets

In your GitHub repo:

1. Go to **Settings → Secrets and variables → Actions**
2. Add these secrets:

| Name | Value |
|------|-------|
| `DOCKER_USER` | Your Docker Hub username |
| `DOCKER_TOKEN` | Token from Step 5 |
| `DEPLOY_HOST` | Your VPS IP (e.g., `192.168.1.10`) |
| `DEPLOY_USER` | `root` |
| `DEPLOY_KEY` | Your SSH private key (see Step 7) |

### Step 7 — Generate SSH key for GitHub

On your local machine:

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/github_deploy -C "github-actions"
# Press Enter twice (no passphrase)
```

Add public key to VPS:

```bash
cat ~/.ssh/github_deploy.pub | ssh root@YOUR_VPS_IP 'cat >> ~/.ssh/authorized_keys'
```

Copy private key to GitHub:

```bash
cat ~/.ssh/github_deploy
# Copy entire output (including BEGIN and END lines)
# Paste into DEPLOY_KEY secret
```

### Step 8 — Verify deploy.yml is configured

The workflow in `.github/workflows/deploy.yml` should look like:

```yaml
name: Build & Deploy to DigitalOcean

on:
  push:
    branches: [stage]

jobs:
  build-and-deploy:
    runs-on: ubuntu-latest

    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      - name: Log in to Docker Hub
        uses: docker/login-action@v3
        with:
          username: ${{ secrets.DOCKER_USER }}
          password: ${{ secrets.DOCKER_TOKEN }}

      - name: Build and push image to Docker Hub
        uses: docker/build-push-action@v5
        with:
          context: .
          file: docker/Dockerfile
          push: true
          tags: |
            ${{ secrets.DOCKER_USER }}/chatwoot-custom:latest
            ${{ secrets.DOCKER_USER }}/chatwoot-custom:${{ github.sha }}
          cache-from: type=gha
          cache-to: type=gha,mode=max

      - name: Setup SSH
        run: |
          mkdir -p ~/.ssh
          echo "${{ secrets.DEPLOY_KEY }}" > ~/.ssh/deploy_key
          chmod 600 ~/.ssh/deploy_key
          ssh-keyscan -H ${{ secrets.DEPLOY_HOST }} >> ~/.ssh/known_hosts

      - name: Pull latest image and redeploy
        run: |
          ssh -i ~/.ssh/deploy_key ${{ secrets.DEPLOY_USER }}@${{ secrets.DEPLOY_HOST }} << 'EOF'
          cd /opt/chatwoot
          docker-compose -f docker-compose.deploy.yaml pull
          docker-compose -f docker-compose.deploy.yaml up -d
          docker-compose -f docker-compose.deploy.yaml exec -T rails bundle exec rails db:migrate
          EOF

      - name: Verify deployment
        run: |
          ssh -i ~/.ssh/deploy_key ${{ secrets.DEPLOY_USER }}@${{ secrets.DEPLOY_HOST }} << 'EOF'
          echo "Checking container status..."
          docker ps --filter "name=chatwoot" --format "table {{.Names}}\t{{.Status}}"
          EOF
```

This workflow:
1. Builds Docker image from `docker/Dockerfile`
2. Tags it with `:latest` and commit SHA
3. Pushes to Docker Hub
4. SSH into your VPS
5. Pulls new image
6. Restarts all containers
7. Runs DB migrations automatically

---

## First Deployment

### Step 9 — Create .env on VPS

SSH into VPS:

```bash
ssh root@YOUR_VPS_IP
```

Create `.env`:

```bash
nano /opt/chatwoot/.env
```

Copy from `.env.example` in the repo and fill in:

```env
DOCKER_USER=yourusername
SECRET_KEY_BASE=$(openssl rand -hex 64)
POSTGRES_PASSWORD=SuperSecurePassword123!
REDIS_PASSWORD=AnotherSecurePassword456!
FRONTEND_URL=http://YOUR_VPS_IP:3000
GOOGLE_OAUTH_CLIENT_ID=your_client_id
GOOGLE_OAUTH_CLIENT_SECRET=your_client_secret
```

Press `Ctrl+X` → `Y` → `Enter` to save.

**Generate strong passwords:**
```bash
openssl rand -base64 32
```

### Step 10 — Clone repository

```bash
cd /opt/chatwoot
git clone -b stage https://github.com/YOUR_USERNAME/chatwoot.git .
```

### Step 11 — Log Docker in to Docker Hub

On VPS:

```bash
docker login
# Enter Docker Hub username + password/token
```

### Step 12 — First manual pull and start

```bash
cd /opt/chatwoot
docker-compose -f docker-compose.deploy.yaml pull
docker-compose -f docker-compose.deploy.yaml up -d
```

Wait for containers to start (~30 seconds):

```bash
docker ps
```

You should see 4 containers: `rails`, `sidekiq`, `postgres`, `redis`.

### Step 13 — Verify Rails is running

```bash
docker-compose -f docker-compose.deploy.yaml logs rails
```

Look for:

```
Listening on http://0.0.0.0:3000
```

### Step 14 — Access your app

Open browser:

```
http://YOUR_VPS_IP:3000
```

You should see Chatwoot login screen ✅

---

## Ongoing Deployments

From now on, every time you push to the `stage` branch:

```bash
git add .
git commit -m "feat: add new feature"
git push origin stage
```

**GitHub Actions automatically:**
1. Builds image (~5 min with cache)
2. Pushes to Docker Hub
3. SSH into VPS
4. Pulls new image
5. Restarts containers
6. Runs migrations

**No manual steps needed!**

Monitor in GitHub → **Actions** tab.

---

## Monitoring & Troubleshooting

### View Logs

Real-time Rails logs:

```bash
docker-compose -f docker-compose.deploy.yaml logs -f rails
```

All service logs:

```bash
docker-compose -f docker-compose.deploy.yaml logs -f
```

### Check Container Status

```bash
docker ps
docker stats
```

### Container won't start

```bash
docker-compose -f docker-compose.deploy.yaml ps
docker-compose -f docker-compose.deploy.yaml logs
```

Check `.env` variables are all set correctly.

### Database migration failed

```bash
docker-compose -f docker-compose.deploy.yaml exec rails bundle exec rails db:migrate
```

### Port 3000 in use

```bash
lsof -i :3000
kill -9 PID
docker-compose -f docker-compose.deploy.yaml restart rails
```

### Need to rollback to previous image

Edit `.env`:

```bash
# Change to previous commit SHA
DOCKER_USER=yourusername/chatwoot-custom:PREVIOUS_SHA
```

Then:

```bash
docker-compose -f docker-compose.deploy.yaml pull
docker-compose -f docker-compose.deploy.yaml up -d
```

---

## Production-Ready Improvements

### Nginx Reverse Proxy + SSL

Add to `docker-compose.deploy.yaml` for HTTPS:

```yaml
nginx:
  image: nginx:alpine
  container_name: chatwoot-nginx
  restart: always
  ports:
    - "80:80"
    - "443:443"
  volumes:
    - ./nginx.conf:/etc/nginx/nginx.conf:ro
    - ./certbot/:/etc/letsencrypt/:ro
  depends_on:
    - rails
  networks:
    - chatwoot
```

Get SSL certificate with Let's Encrypt:

```bash
docker run --rm -v /opt/chatwoot/certbot:/etc/letsencrypt certbot/certbot certonly --standalone -d yourdomain.com
```

### Backup Database

Cron job on VPS:

```bash
# Backup every day at 2 AM
0 2 * * * docker exec chatwoot-postgres pg_dump -U postgres chatwoot | gzip > /opt/chatwoot/backups/db-$(date +\%Y\%m\%d).sql.gz
```

### Monitor with UptimeRobot

Set up at [UptimeRobot](https://uptimerobot.com):
- Monitor URL: `http://YOUR_VPS_IP:3000`
- Check interval: 5 minutes
- Get alerts if down

---

## Checklist

- [ ] DigitalOcean VPS created (Ubuntu 22.04, 4GB+)
- [ ] Docker installed on VPS
- [ ] Docker Hub account + `chatwoot-custom` repo created
- [ ] GitHub secrets set (all 5)
- [ ] SSH key generated and added to VPS
- [ ] `.env` created on VPS with all values
- [ ] Repository cloned to VPS
- [ ] First manual deploy successful
- [ ] App accessible at `http://YOUR_VPS_IP:3000`
- [ ] Push to `stage` branch triggers GitHub Actions
- [ ] New code automatically deploys

---

**You're ready to deploy! Follow the steps above and you'll have a fully automated CI/CD pipeline. 🚀**
