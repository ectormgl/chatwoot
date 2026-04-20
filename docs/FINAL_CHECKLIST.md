# Final Deployment Checklist

## Before First Push

### Code Review
- [ ] Backend fixes applied (S1-G5 issues from security audit)
- [ ] Frontend CRUD components created (EventFormModal, updated EventDetailModal)
- [ ] All i18n keys added (EN + PT_BR)
- [ ] Native buttons (no woot-button errors)
- [ ] API methods wired up (create/update/delete/fetch)
- [ ] Store actions dispatch correctly

### Files to Commit
```bash
git status
```

Expected changes:
```
 M .github/workflows/deploy.yml
 M app/javascript/dashboard/api/agenda.js
 M app/javascript/dashboard/store/modules/agenda.js
 M app/javascript/dashboard/components/widgets/agenda/EventDetailModal.vue
 M app/javascript/dashboard/components/widgets/agenda/CalendarHeader.vue
 M app/javascript/dashboard/components/widgets/agenda/EventCard.vue
 M app/javascript/dashboard/routes/dashboard/agenda/Index.vue
 M app/javascript/dashboard/i18n/locale/en/agenda.json
 M app/javascript/dashboard/i18n/locale/pt_BR/agenda.json
 M app/services/integrations/google_calendar_service.rb
 M app/controllers/api/v1/accounts/agenda_controller.rb
 M app/controllers/api/v1/accounts/integrations/google_calendar_controller.rb
 M app/controllers/google_calendar/callbacks_controller.rb

?? app/javascript/dashboard/components/widgets/agenda/EventFormModal.vue
?? docker-compose.deploy.yaml
?? .env.example
?? docs/DEPLOYMENT_GUIDE.md
?? docs/QUICK_START.md
?? docs/ARCHITECTURE.txt
?? docs/vps-init.sh
```

### Pre-commit Tests
```bash
# Optional: Run local tests if you have them set up
npm run lint
# bundle exec rubocop
```

### Commit
```bash
git add .
git commit -m "feat: implement Google Calendar CRUD + GitHub Actions deployment

- Add event create/update/delete endpoints with validation
- Implement secure OAuth token refresh + error recovery
- Fix stale calendar ID recovery on reconnect
- Add EventFormModal for create/edit flow
- Add Edit/Delete to EventDetailModal
- Implement store actions with optimistic updates
- Add i18n strings for all CRUD operations
- Replace woot-button with native buttons
- Add GitHub Actions CI/CD workflow
- Add docker-compose.deploy.yaml for VPS
- Include comprehensive deployment guides"

git push origin stage
```

---

## GitHub Actions Setup

### GitHub Secrets
In your repo: **Settings → Secrets and variables → Actions → New repository secret**

| Secret | Value | Example |
|--------|-------|---------|
| `DOCKER_USER` | Docker Hub username | `ectorkyrios` |
| `DOCKER_TOKEN` | Docker Hub access token | `dckr_pat_xxx...` |
| `DEPLOY_HOST` | VPS IP address | `192.168.1.10` |
| `DEPLOY_USER` | SSH user on VPS | `root` |
| `DEPLOY_KEY` | SSH private key | `-----BEGIN RSA PRIVATE KEY-----...` |

**Generate DEPLOY_KEY:**
```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/github_deploy
# (no passphrase)

# Add public key to VPS
cat ~/.ssh/github_deploy.pub | ssh root@YOUR_VPS_IP 'cat >> ~/.ssh/authorized_keys'

# Copy to GitHub secret (private key)
cat ~/.ssh/github_deploy
```

---

## DigitalOcean VPS Setup

### Step 1: Create VPS
- [ ] DigitalOcean account created
- [ ] Droplet created: Ubuntu 22.04 LTS, 4GB RAM
- [ ] IP address noted: `_______________`

### Step 2: SSH Setup
```bash
# From your local machine
ssh-copy-id -i ~/.ssh/github_deploy root@YOUR_VPS_IP
ssh root@YOUR_VPS_IP  # Should work without password
```

### Step 3: VPS Initialization
**Option A (Automated - recommended):**
```bash
# Download and run init script
curl -s https://raw.githubusercontent.com/YOUR_USERNAME/chatwoot/stage/docs/vps-init.sh | bash
```

**Option B (Manual - see QUICK_START.md):**
```bash
ssh root@YOUR_VPS_IP

# Install Docker (see docs/QUICK_START.md Step 2)
# Create /opt/chatwoot directory
# Clone repo
# Create .env file
# Log into Docker Hub
```

### Step 4: Create .env
On VPS: `/opt/chatwoot/.env`

```env
DOCKER_USER=your_docker_username
SECRET_KEY_BASE=$(openssl rand -hex 64)
POSTGRES_USERNAME=postgres
POSTGRES_PASSWORD=$(openssl rand -base64 32)
REDIS_PASSWORD=$(openssl rand -base64 32)
FRONTEND_URL=http://192.168.1.10:3000
GOOGLE_OAUTH_CLIENT_ID=...
GOOGLE_OAUTH_CLIENT_SECRET=...
```

### Step 5: Manual First Deploy
```bash
cd /opt/chatwoot
docker login  # Enter Docker Hub credentials
docker-compose -f docker-compose.deploy.yaml pull
docker-compose -f docker-compose.deploy.yaml up -d

# Wait 30 seconds
docker ps
docker-compose -f docker-compose.deploy.yaml logs rails | tail -20
```

### Step 6: Access App
```
Open browser: http://YOUR_VPS_IP:3000
Should see Chatwoot login screen ✅
```

---

## Verify Everything Works

### Frontend Tests
- [ ] Load `/agenda` page
- [ ] See calendar view (month/week/day)
- [ ] Click "New Event" button
- [ ] Fill form, click "Create"
- [ ] Event appears on calendar
- [ ] Click event → "Edit" button works
- [ ] Click event → "Delete" button + confirm works
- [ ] Check browser console (no errors)

### Backend Tests
```bash
# On VPS
docker exec chatwoot-rails bundle exec rails console

# Test CRUD
event = { title: "Test", start_time: "2026-04-20T10:00:00Z", end_time: "2026-04-20T11:00:00Z" }
account = Account.first
service = Integrations::GoogleCalendarService.new(account)

# Should NOT error if connected
service.configured?
service.fetch_events(start_date: Date.today, end_date: Date.today)
```

### Deployment Test
```bash
# Make a small change locally
echo "# test comment" >> README.md

git add README.md
git commit -m "test: trigger GitHub Actions"
git push origin stage

# Go to GitHub → Actions tab
# Should see workflow running
# Should complete in ~5 minutes
```

---

## Production Readiness

### Before Going Live
- [ ] Domain DNS pointing to VPS IP (or keep `http://IP:3000` for now)
- [ ] SSL certificate (optional for MVP, recommended for production)
- [ ] Email configured (.env SMTP_* variables)
- [ ] Database backups scheduled
- [ ] Monitoring/uptime alerts set up
- [ ] Tested create/edit/delete multiple times
- [ ] Tested with real Google Calendar account
- [ ] Tested refresh after token expiry
- [ ] Confirmed OAuth reconnect keeps calendar

### Monitoring Setup
```bash
# Real-time logs on VPS
ssh root@YOUR_VPS_IP
cd /opt/chatwoot
docker-compose -f docker-compose.deploy.yaml logs -f

# Or from local machine
ssh root@YOUR_VPS_IP 'cd /opt/chatwoot && docker-compose -f docker-compose.deploy.yaml logs -f rails'

# Set up monitoring service (e.g., UptimeRobot)
```

---

## What Happens Next

### Every Time You Push to `stage` Branch
1. GitHub Actions automatically builds Docker image
2. Tests & lints run (if configured)
3. Image pushed to Docker Hub
4. SSH into VPS
5. Pull new image
6. Restart containers
7. Run DB migrations
8. New code is live (~5 min total)

### No Manual Steps Required After Setup! 🎉

---

## Support & Troubleshooting

### Common Issues

**"Containers won't start"**
```bash
docker-compose -f docker-compose.deploy.yaml logs
```

**"Port 3000 already in use"**
```bash
lsof -i :3000
kill -9 PID
docker-compose -f docker-compose.deploy.yaml restart rails
```

**"Google Calendar says 'not found'"**
This is normal on first access after long gap. Backend auto-recovers. Check logs:
```bash
docker-compose -f docker-compose.deploy.yaml logs rails | grep "calendar_id not found"
```

**"Deployments failing"**
Check GitHub Actions logs: GitHub repo → Actions tab → Latest run → click job name

---

## Final Verification List

- [ ] Code committed and pushed to `stage`
- [ ] GitHub Actions completed successfully
- [ ] VPS containers are running
- [ ] App accessible at `http://YOUR_VPS_IP:3000`
- [ ] Can create events
- [ ] Can edit events  
- [ ] Can delete events
- [ ] Events sync with Google Calendar
- [ ] Can disconnect/reconnect OAuth without losing calendar

---

**You're ready to deploy! Push to stage and watch GitHub Actions do the rest.** 🚀
