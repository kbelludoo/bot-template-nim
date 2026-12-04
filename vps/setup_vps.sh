#!/usr/bin/env bash
# ==============================================================================
# ⚡ VALOR IDLE BOT — INSTALADOR E CONFIGURADOR 100% NATIVO EM NIM 2.2+
# Zero dependências externas (sem Node.js, sem Puppeteer, sem npm).
# Executa diretamente o binário compilado com orquestração nativa de Chromium.
# ==============================================================================
set -e

echo "================================================================================"
echo "    🚀 INSTALAÇÃO DO VALOR IDLE BOT (100% NATIVE NIM 2.2+ ZERO-GC) NA VPS 🚀    "
echo "================================================================================"

# 1. Atualização e dependências do sistema
echo "[1/4] Instalando dependências de sistema (Chromium & compiladores C)..."
sudo apt-get update -y
sudo apt-get install -y curl wget git build-essential libssl-dev chromium-browser ca-certificates

# 2. Instalação do compilador Nim (se não estiver instalado)
if ! command -v nim &> /dev/null; then
    echo "[2/4] Compilador Nim não encontrado. Instalando Nim nativo via Choosenim..."
    curl https://nim-lang.org/choosenim/init.sh -sSf | sh -s -- -y
    export PATH="$HOME/.nimble/bin:$PATH"
    echo 'export PATH="$HOME/.nimble/bin:$PATH"' >> ~/.bashrc
fi

echo "[3/4] Verificando versão do compilador Nim:"
nim --version

# 3. Compilação do binário único de alta performance
CURRENT_DIR=$(pwd)
CURRENT_USER=$(whoami)
PROFILE_DIR="$CURRENT_DIR/vps/chrome-profile"
mkdir -p "$PROFILE_DIR"

echo "[4/4] Compilando motor completo em Nim nativo (--mm:orc -d:release)..."
nim c --mm:orc -d:release -d:ssl -o:valor-idle-bot main.nim

# 4. Configuração do serviço systemd
SERVICE_FILE="/etc/systemd/system/valor-idle-bot.service"

sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=Valor Idle Bot 100% Native Nim Engine
After=network.target

[Service]
Type=simple
User=$CURRENT_USER
WorkingDirectory=$CURRENT_DIR
ExecStart=$CURRENT_DIR/valor-idle-bot --config accounts.json
Restart=always
RestartSec=5s
LimitNOFILE=65535
MemoryMax=256M

# Variáveis de ambiente nativas
Environment=PORT=3099
Environment=NIM_RTL_DIR=$CURRENT_DIR
Environment=CHROME_USER_DATA_DIR=$PROFILE_DIR
Environment=CHROME_BIN=/usr/bin/chromium-browser

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable valor-idle-bot
sudo systemctl restart valor-idle-bot

echo "================================================================================"
echo "✅ INSTALAÇÃO 100% NATIVA NIM 2.2+ CONCLUÍDA COM SUCESSO!"
echo "🌐 Dashboard Web Ativo em: http://$(curl -s ifconfig.me):3099/"
echo "📁 Perfil Chrome Persistente: $PROFILE_DIR"
echo "📋 Ver logs em tempo real: sudo journalctl -u valor-idle-bot -f"
echo "🛑 Parar bot:              sudo systemctl stop valor-idle-bot"
echo "🔄 Reiniciar bot:          sudo systemctl restart valor-idle-bot"
echo "================================================================================"
