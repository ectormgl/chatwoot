# Chatwoot + Google Calendar Deployment Documentation

## 📚 Documentation Index

Start here based on your needs:

### Quick Start (30-40 minutes)
**→ [QUICK_START.md](QUICK_START.md)**
- Condensed checklist format
- 5 phases: GitHub setup → VPS setup → Deploy → Test → Verify
- Best for: "Just tell me the steps"

### Complete Guide (60+ minutes)
**→ [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)**
- Detailed explanations for every step
- Troubleshooting section
- Production-ready improvements (Nginx, SSL, backups)
- Best for: "I want to understand everything"

### Architecture & Design
**→ [ARCHITECTURE.txt](ARCHITECTURE.txt)**
- Visual diagrams of the system
- Data flow examples
- Security layers
- CI/CD pipeline visualization

### Final Checklist
**→ [FINAL_CHECKLIST.md](FINAL_CHECKLIST.md)**
- Pre-deployment verification
- GitHub & VPS setup checklist
- Deployment testing
- Troubleshooting reference

### VPS Initialization Script
**→ [vps-init.sh](vps-init.sh)**
- Automated setup script for VPS
- Installs Docker
- Creates project directory
- Usage: `curl ... | bash`

### Implementation Summary
**→ [DEPLOYMENT_SUMMARY.txt](DEPLOYMENT_SUMMARY.txt)**
- What was built
- Files changed
- Security improvements
- What to do next

---

## 🚀 Deployment Steps at a Glance

### 1️⃣ GitHub Setup (10 min)
```bash
# Add 5 secrets to GitHub Actions
# See FINAL_CHECKLIST.md for details
```

### 2️⃣ VPS Creation (5 min)
```bash
# Create DigitalOcean Droplet
# Ubuntu 22.04 LTS, 4GB RAM
```

### 3️⃣ VPS Initialization (10 min)
```bash
ssh root@YOUR_VPS_IP
curl https://raw.githubusercontent.com/YOUR_USERNAME/chatwoot/stage/docs/vps-init.sh | bash
```

### 4️⃣ Configure .env (5 min)
```bash
nano /opt/chatwoot/.env
# Fill in secrets, Google OAuth, domain
```

### 5️⃣ First Deploy (10 min)
```bash
cd /opt/chatwoot
docker login
docker-compose -f docker-compose.deploy.yaml up -d
# Wait 30 seconds
docker ps
```

### 6️⃣ Test (5 min)
```
Browser: http://YOUR_VPS_IP:3000
Create → Edit → Delete events ✅
```

---

## 📋 Key Features Implemented

✅ **Backend:**
- Event CRUD (create/update/delete)
- OAuth token refresh + error recovery
- Stale calendar recovery
- Security: SSL, timeouts, validation, encryption

✅ **Frontend:**
- EventFormModal (create/edit form)
- EventDetailModal (view + edit/delete)
- CalendarHeader (new event button)
- All UI strings (EN + PT_BR)

✅ **DevOps:**
- GitHub Actions CI/CD
- Docker multi-stage build
- Automated VPS deployment
- DB migrations on deploy

---

## 🔒 Security Checklist

- [x] OAuth tokens encrypted in database
- [x] Refresh tokens auto-managed
- [x] Event IDs validated
- [x] SSL verification on external calls
- [x] HTTP timeouts (3s)
- [x] Timezone handling
- [x] Auth errors clear tokens
- [x] SSH key deployment (no passwords)
- [x] Secrets in GitHub Actions (not hardcoded)
- [x] Docker image tagged by commit SHA

---

## 🛠 Common Commands

### On VPS
```bash
# View logs
docker-compose -f docker-compose.deploy.yaml logs -f rails

# Restart services
docker-compose -f docker-compose.deploy.yaml restart rails

# Access Rails console
docker exec -it chatwoot-rails bundle exec rails console

# View running containers
docker ps
```

### GitHub
```bash
# Trigger deployment
git push origin stage

# View workflow
GitHub repo → Actions tab
```

---

## ❓ Troubleshooting

| Problem | Solution |
|---------|----------|
| Containers won't start | `docker-compose logs` → check .env |
| Port 3000 in use | `lsof -i :3000` → `kill -9 PID` |
| GitHub Actions fails | Check Actions tab → view logs |
| Google Calendar 404 | Normal on first access, auto-recovers |
| SSH fails | Verify key in `~/.ssh/authorized_keys` |

See **DEPLOYMENT_GUIDE.md** for detailed troubleshooting.

---

## 📞 Support Resources

- **GitHub Actions logs**: GitHub repo → Actions tab → Latest run
- **VPS logs**: `docker-compose logs -f`
- **Rails console**: `docker exec -it chatwoot-rails bash`
- **Database**: `docker exec chatwoot-postgres psql -U postgres chatwoot`

---

## ✅ Next Steps After Deployment

1. **Add domain + SSL** (Let's Encrypt)
2. **Configure email** (SMTP)
3. **Set up backups** (daily DB dumps)
4. **Monitor uptime** (UptimeRobot)
5. **Optimize performance** (caching, CDN)

---

## 📖 Document Navigation

```
docs/
├── README.md (you are here)
├── QUICK_START.md (fast track - 30 min)
├── DEPLOYMENT_GUIDE.md (complete - 60+ min)
├── FINAL_CHECKLIST.md (verification)
├── ARCHITECTURE.txt (visual diagrams)
├── DEPLOYMENT_SUMMARY.txt (what was built)
├── vps-init.sh (auto setup)
└── plans/
    ├── PLAN_1_BACKEND_STABILIZATION.md
    └── PLAN_2_FRONTEND_CRUD_UI.md
```

---

## 🎯 Start Here

**First time?** → Read [QUICK_START.md](QUICK_START.md) (30 min)

**Want details?** → Read [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) (60 min)

**Ready to deploy?** → Use [FINAL_CHECKLIST.md](FINAL_CHECKLIST.md)

**Need reference?** → Check [ARCHITECTURE.txt](ARCHITECTURE.txt)

---

**Everything is ready to deploy. You've got this! 🚀**
