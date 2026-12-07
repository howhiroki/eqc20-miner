#!/usr/bin/env bash
# EQC-20 QNTM CLI miner — one-command EC2 install.
# Installs Node 24 if needed, clones the official eqc20-cli, generates (or accepts)
# a dedicated hot mining wallet, and installs a systemd service running mine:loop.
# NEVER paste your main wallet key here. The miner only ever holds gas money.
set -e
cd ~
echo "=== EQC-20 QNTM miner install ==="

# 1. Node 22+ (CLI needs >=22.21, 24 LTS recommended)
if ! command -v node >/dev/null 2>&1 || [ "$(node -v | cut -d. -f1 | tr -d v)" -lt 22 ]; then
  echo "Installing Node.js 24 LTS..."
  curl -fsSL https://deb.nodesource.com/setup_24.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi
echo "Node: $(node -v)"

# 2. CLI (official repo, zero npm deps — no npm install needed)
if [ -d eqc20-cli ]; then (cd eqc20-cli && git pull -q); else git clone -q https://github.com/EQC20/eqc20-cli.git; fi
cd eqc20-cli

# 3. Sanity check (no wallet, no spending)
node src/cli.ts selftest

# 4. Wallet: generate a FRESH dedicated hot wallet (recommended) or paste one blind
ENV_FILE=/etc/eqc20-miner.env
echo ""
echo "Wallet: [1] generate a fresh hot mining wallet (recommended)"
echo "        [2] paste an existing dedicated hot wallet key (blind, never shown)"
read -p "Choice [1]: " CHOICE
CHOICE=${CHOICE:-1}
if [ "$CHOICE" = "2" ]; then
  read -s -p "Paste private key (0x...): " KEY; echo ""
  ADDR=$(EQC20_PRIVATE_KEY="$KEY" node src/cli.ts balance 2>/dev/null | grep -i -m1 "address" || true)
else
  OUT=$(node src/cli.ts wallet)
  KEY=$(echo "$OUT" | grep -i "private key" | grep -o "0x[0-9a-fA-F]*")
  ADDR=$(echo "$OUT" | grep -i "address" | grep -o "0x[0-9a-fA-F]*" | head -1)
  echo ""
  echo "Generated mining wallet: $ADDR"
  echo "This address holds ONLY gas money. Never send more than ~0.01 ETH to it."
fi

# 5. Gas cap + threads
read -p "Max gas price in gwei — miner pauses above this [10]: " MAXGWEI
MAXGWEI=${MAXGWEI:-10}
THREADS=$(( $(nproc) > 1 ? $(nproc) - 1 : 1 ))
echo "Using $THREADS worker threads (CPUs: $(nproc))."

# 6. Write env file, root-only (key never in the repo or chat)
sudo bash -c "cat > $ENV_FILE <<ENV
EQC20_RPC_URL=https://ethereum.publicnode.com
EQC20_PRIVATE_KEY=$KEY
EQC20_MAX_GWEI=$MAXGWEI
EQC20_SERVER_URL=https://eqc20.com
EQC20_CHAIN_ID=1
EQC20_DEPLOY_TX=0x83ebf1d3085b594d367ca4b0a189a6bb3cd27ea6979ff8708d99c8ce3788b74a
ENV
chmod 600 $ENV_FILE"

# 7. systemd service: mine:loop in background, auto-restart
sudo bash -c "cat > /etc/systemd/system/eqc20-miner.service <<SVC
[Unit]
Description=EQC-20 QNTM CLI miner
After=network-online.target
Wants=network-online.target
[Service]
Type=simple
User=$USER
WorkingDirectory=$HOME/eqc20-cli
EnvironmentFile=$ENV_FILE
ExecStart=/usr/bin/node --use-env-proxy src/cli.ts mine --loop --threads $THREADS --max-gwei $MAXGWEI
Restart=always
RestartSec=10
[Install]
WantedBy=multi-user.target
SVC
systemctl daemon-reload
systemctl enable eqc20-miner.service"

echo ""
echo "=== Fund the wallet, then start ==="
echo "Send 0.005 - 0.01 ETH (gas only) to: $ADDR"
echo "At ~1 gwei each mint costs ~0.000026 ETH, so 0.005 ETH covers ~190 mints."
echo "Then start mining with:  sudo systemctl start eqc20-miner"
echo "Watch it with:           sudo journalctl -u eqc20-miner -f"
echo "Stop it with:            sudo systemctl stop eqc20-miner"
echo "Check balance with:      cd ~/eqc20-cli && npm run balance"
