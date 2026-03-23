# SOL EMA Monitor — 5s K线策略系统

基于 **Birdeye** + **Helius** API，监控 Solana 新币，用 5 秒 K 线执行 EMA9/EMA20 策略，自动向交易机器人发送买卖信号。

---

## 功能概述

| 功能 | 说明 |
|------|------|
| Webhook 接收 | 从扫描服务器接收新币，立即加入白名单 |
| 立即买入信号 | 代币加入白名单后，即刻向机器人发送买入 |
| 5s K 线构建 | 每秒拉取 Birdeye 价格，自聚合 5 秒 OHLCV |
| EMA 策略 | EMA9 下穿 EMA20 且 EMA20 向下，连续 2 bar 确认后卖出 |
| 防震荡机制 | 需连续 N 根 K 线同时满足条件，避免假突破 |
| 30 分钟退出 | Token 年龄 > 30 min，自动发卖出信号并移出白名单 |
| 实时 Dashboard | WebSocket 推送，展示所有白名单代币、EMA 值、信号记录 |

---

## 目录结构

```
sol-ema-monitor/
├── src/
│   ├── index.js          # 主入口，HTTP + WebSocket 服务
│   ├── monitor.js        # 核心监控引擎（价格轮询、K线、策略）
│   ├── ema.js            # EMA 计算 + 信号逻辑
│   ├── birdeye.js        # Birdeye API 封装
│   ├── webhookSender.js  # 向机器人发买卖信号
│   ├── wsHub.js          # WebSocket 广播
│   ├── logger.js         # 日志（console + 文件）
│   └── routes/
│       ├── webhook.js    # POST /webhook/add-token（接收新币）
│       └── dashboard.js  # GET /api/dashboard 等
├── public/
│   └── index.html        # Dashboard 前端（自包含 HTML）
├── logs/                 # 运行日志、信号日志
├── .env.example          # 环境变量模板
└── package.json
```

---

## 快速部署（腾讯云 Ubuntu）

### 1. 安装 Node.js 18+

```bash
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt-get install -y nodejs
node -v   # 应显示 v18.x
```

### 2. 克隆仓库 & 安装依赖

```bash
git clone https://github.com/YOUR_USERNAME/sol-ema-monitor.git
cd sol-ema-monitor
npm install
```

### 3. 配置环境变量

```bash
cp .env.example .env
nano .env
```

填入以下内容：

```env
BIRDEYE_API_KEY=your_birdeye_premium_plus_key
HELIUS_API_KEY=your_helius_developer_key   # 备用，当前主要用 Birdeye

TRADING_BOT_BUY_URL=http://43.162.112.89:3002/webhook/new-token
TRADING_BOT_SELL_URL=http://43.162.112.89:3002/force-sell

PORT=3001
TOKEN_MAX_AGE_MINUTES=30
EMA_FAST=9
EMA_SLOW=20
EMA_CONFIRM_BARS=2
KLINE_INTERVAL_SEC=5
PRICE_POLL_INTERVAL_MS=1000
```

### 4. 用 PM2 守护进程运行

```bash
sudo npm install -g pm2
pm2 start src/index.js --name sol-ema-monitor
pm2 save
pm2 startup   # 设置开机自启
```

### 5. 开放防火墙端口

```bash
# 腾讯云控制台安全组添加入站规则：TCP 3001
# 或命令行：
sudo ufw allow 3001/tcp
```

### 6. 访问 Dashboard

```
http://YOUR_SERVER_IP:3001
```

---

## API 说明

### 接收新币（来自扫描服务器）

```bash
curl -X POST http://YOUR_SERVER:3001/webhook/add-token \
  -H "Content-Type: application/json" \
  -d '{"network":"solana","address":"BWJ7zJauzatao4FsBnGdVsqdBi3k5NbgSY62noZApump","symbol":"Nana"}'
```

响应：
```json
{ "ok": true }
```

### 查看 Dashboard 数据（REST）

```bash
curl http://YOUR_SERVER:3001/api/dashboard
curl http://YOUR_SERVER:3001/api/tokens
curl http://YOUR_SERVER:3001/api/signals
```

### 手动移除代币（自动发卖出信号）

```bash
curl -X DELETE http://YOUR_SERVER:3001/api/tokens/TOKEN_ADDRESS
```

### 健康检查

```bash
curl http://YOUR_SERVER:3001/webhook/status
```

---

## 策略逻辑详解

### 买入信号
- 代币加入白名单后，**立即**发送买入 webhook 到机器人。

### 卖出信号（EMA 策略）
```
触发条件：
  EMA9 < EMA20   （EMA9 下穿 EMA20）
  AND
  EMA20_now < EMA20_prev   （EMA20 向下倾斜）
  AND
  上述条件连续满足 >= EMA_CONFIRM_BARS（默认 2）根 5s K线
```

### 防震荡机制
- 单根 K 线触发不卖出，避免价格短暂回调误判。
- 卖出后，若价格重新回升（EMA9 > EMA20），重置计数器，允许再次触发。
- `EMA_CONFIRM_BARS=2` 可在 `.env` 中调大（如 3）以更保守。

### 退出机制
- Token 存活 > `TOKEN_MAX_AGE_MINUTES`（默认 30 分钟）→ 自动发卖出信号并移出白名单。

---

## 发出的 Webhook 信号格式

**买入：**
```json
POST http://43.162.112.89:3002/webhook/new-token
{"mint": "TOKEN_ADDRESS", "symbol": "TOKEN_SYMBOL"}
```

**卖出：**
```json
POST http://43.162.112.89:3002/force-sell
{"mint": "TOKEN_ADDRESS", "signal": "SELL"}
```

---

## 日志文件

| 文件 | 内容 |
|------|------|
| `logs/monitor.log` | 全量运行日志 |
| `logs/signals.log` | 仅信号事件（买卖） |

```bash
tail -f logs/monitor.log     # 实时查看
tail -f logs/signals.log     # 仅看信号
pm2 logs sol-ema-monitor     # PM2 日志
```

---

## 常见问题

**Q: Birdeye 429 超频错误？**
A: Premium Plus 限制较宽松，默认每代币每秒 1 次轮询（50ms 间隔）。若同时监控 > 20 个代币，可适当增大 `PRICE_POLL_INTERVAL_MS`。

**Q: 首次加入代币时 EMA 显示 WARMING UP？**
A: 正常，EMA20 需要至少 20 根 K 线（100 秒）才能计算。期间不会触发卖出信号。

**Q: 机器人 Webhook 没收到信号？**
A: 检查 `TRADING_BOT_BUY_URL` / `TRADING_BOT_SELL_URL` 是否填写正确，以及目标服务器是否在线。查看 `logs/signals.log` 确认发送状态。

---

## OpenClaw 自动部署提示

上传到 GitHub 后，可在腾讯云服务器上用 OpenClaw 执行以下命令完成部署：

```bash
cd sol-ema-monitor
npm install
cp .env.example .env
# 编辑 .env 填入 API Key
npm start
```
