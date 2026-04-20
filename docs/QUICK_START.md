# Quick Start Deployment Checklist

## Phase 1: GitHub Setup (10 min)

- [ ] Add `DOCKER_USER` secret (your Docker Hub username)
- [ ] Add `DOCKER_TOKEN` secret (from hub.docker.com Account Settings → Security)
- [ ] Generate SSH key: `ssh-keygen -t rsa -b 4096 -f ~/.ssh/github_deploy` (no passphrase)
- [ ] Add `DEPLOY_KEY` secret (private key content from above)
- [ ] Add `DEPLOY_HOST` secret (your VPS IP, e.g., 192.168.1.10)
- [ ] Add `DEPLOY_USER` secret (usually `root`)
- [ ] Commit and push changes:
  ```bash
  git add .github/workflows/deploy.yml docker-compose.deploy.yaml .env.example
  git commit -m "ci: add GitHub Actions CI/CD + Docker deployment"
  git push origin stage
  ```

## Phase 2: DigitalOcean VPS Setup (15 min)

**On your local machine:**

```bash
# Add public key to VPS
cat ~/.ssh/github_deploy.pub | ssh root@YOUR_VPS_IP 'cat >> ~/.ssh/authorized_keys'
```

**SSH into VPS:**

```bash
ssh root@YOUR_VPS_IP
```

**Install Docker:**

```bash
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg && \
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null && \
sudo apt update && \
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin && \
docker --version
```

**Create project directory:**

```bash
mkdir -p /opt/chatwoot
cd /opt/chatwoot
```

## Phase 3: VPS Configuration (10 min)

**Clone repo on VPS:**

```bash
cd /opt/chatwoot
git clone -b stage https://github.com/YOUR_USERNAME/chatwoot.git .
```

**Create .env file:**

```bash
cat > .env << 'EOF'
DOCKER_USER=yourusername
SECRET_KEY_BASE=$(openssl rand -hex 64)
POSTGRES_USERNAME=postgres
POSTGRES_PASSWORD=$(openssl rand -base64 32)
REDIS_PASSWORD=$(openssl rand -base64 32)
FRONTEND_URL=http://YOUR_VPS_IP:3000
GOOGLE_OAUTH_CLIENT_ID=your_client_id
GOOGLE_OAUTH_CLIENT_SECRET=your_client_secret
EOF
```

**Log into Docker Hub:**

```bash
docker login
# Enter username + password/token
```

## Phase 4: First Deploy (5 min)

**Pull and start containers:**

```bash
cd /opt/chatwoot
docker-compose -f docker-compose.deploy.yaml pull
docker-compose -f docker-compose.deploy.yaml up -d
```

**Wait 30 seconds, then verify:**

```bash
docker ps
docker-compose -f docker-compose.deploy.yaml logs rails | grep "Listening on"
```

**Access app:**

Open browser → `http://YOUR_VPS_IP:3000` ✅

## Phase 5: Automated Deployments (ongoing)

**From now on, just push to `stage` branch:**

```bash
git add .
git commit -m "feat: your feature here"
git push origin stage
```

GitHub Actions will automatically:
1. Build Docker image
2. Push to Docker Hub
3. SSH into VPS
4. Pull new image + restart
5. Run DB migrations

**Monitor in GitHub → Actions tab**

---

## Common Commands

```bash
# View logs on VPS
docker-compose -f docker-compose.deploy.yaml logs -f rails

# Restart a service
docker-compose -f docker-compose.deploy.yaml restart rails

# Stop all containers
docker-compose -f docker-compose.deploy.yaml down

# View running containers
docker ps

# SSH into container
docker exec -it chatwoot-rails bash
```

---

## Troubleshooting

**Containers won't start?**
```bash
docker-compose -f docker-compose.deploy.yaml logs
```

**Port 3000 already in use?**
```bash
lsof -i :3000
kill -9 PID
```

**Database migrations failed?**
```bash
docker-compose -f docker-compose.deploy.yaml exec rails bundle exec rails db:migrate
```

**Need to see GitHub Actions logs?**
Go to: GitHub repo → Actions → Latest workflow run → click job name

---

That's it! You now have fully automated CI/CD deployments to DigitalOcean. 🚀
