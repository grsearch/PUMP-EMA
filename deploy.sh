#!/bin/bash
# ============================================================
# deploy.sh  —  One-shot deploy for Tencent Cloud Ubuntu
# Run: bash deploy.sh
# ============================================================
set -e

echo "========================================="
echo " SOL EMA Monitor — Deploy Script"
echo "========================================="

# 1. Check Node.js
if ! command -v node &> /dev/null; then
  echo "[1/6] Installing Node.js 18..."
  curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
  sudo apt-get install -y nodejs
else
  echo "[1/6] Node.js already installed: $(node -v)"
fi

# 2. Install PM2 globally
if ! command -v pm2 &> /dev/null; then
  echo "[2/6] Installing PM2..."
  sudo npm install -g pm2
else
  echo "[2/6] PM2 already installed: $(pm2 -v)"
fi

# 3. Install dependencies
echo "[3/6] Installing npm dependencies..."
npm install --production

# 4. Create .env if not exists
if [ ! -f .env ]; then
  echo "[4/6] Creating .env from template..."
  cp .env.example .env
  echo ""
  echo "  ⚠️  Please edit .env and fill in your API keys before starting!"
  echo "  Run: nano .env"
  echo ""
else
  echo "[4/6] .env already exists — skipping"
fi

# 5. Create logs directory
mkdir -p logs data
echo "[5/6] Created logs/ and data/ directories"

# 6. Start with PM2
echo "[6/6] Starting service with PM2..."
pm2 stop sol-ema-monitor 2>/dev/null || true
pm2 start ecosystem.config.js
pm2 save

echo ""
echo "========================================="
echo " ✅ Deploy complete!"
echo "========================================="
echo " Dashboard: http://$(curl -s ifconfig.me 2>/dev/null || echo 'YOUR_IP'):${PORT:-3001}"
echo " Webhook:   POST http://localhost:${PORT:-3001}/webhook/add-token"
echo " Status:    pm2 status"
echo " Logs:      pm2 logs sol-ema-monitor"
echo "========================================="
