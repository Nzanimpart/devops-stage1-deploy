#!/bin/bash

#########################################
# DevOps Automated Deployment Script
# Stage 1 - HNG Internship
#########################################

set -euo pipefail

# Color codes for pretty output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Create log file
LOG_FILE="deploy_$(date +%Y%m%d_%H%M%S).log"

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error_log() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR:${NC} $1" | tee -a "$LOG_FILE"
}

# Error handler
handle_error() {
    error_log "Script failed at line $1"
    exit 1
}

trap 'handle_error $LINENO' ERR

# Cleanup function
cleanup() {
    log "🧹 Starting cleanup..."
    
    ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" bash <<'EOF'
set -e

echo "Stopping containers..."
docker stop myapp 2>/dev/null || true
docker rm myapp 2>/dev/null || true
docker rmi myapp:latest 2>/dev/null || true

echo "Removing application files..."
rm -rf ~/app

echo "Removing Nginx configuration..."
sudo rm -f /etc/nginx/sites-enabled/myapp
sudo rm -f /etc/nginx/sites-available/myapp
sudo nginx -t && sudo systemctl reload nginx

echo "✅ Cleanup complete"
EOF

    log "✅ Cleanup successful"
    exit 0
}

# Check for cleanup flag
if [[ "${1:-}" == "--cleanup" ]]; then
    echo "This will remove all deployed resources. Continue? (yes/no)"
    read -r confirm
    if [[ "$confirm" == "yes" ]]; then
        cleanup
    else
        echo "Cleanup cancelled"
        exit 0
    fi
fi

#########################################
# PHASE 1: COLLECT USER INPUT
#########################################

echo "╔════════════════════════════════════════╗"
echo "║   🚀 DevOps Deployment Script         ║"
echo "║   Stage 1 - HNG Internship            ║"
echo "╚════════════════════════════════════════╝"
echo ""

log "📝 Collecting deployment parameters..."

# Git Repository URL
read -p "Enter Git Repository URL: " REPO_URL
if [[ -z "$REPO_URL" ]]; then
    error_log "Repository URL is required"
    exit 1
fi

# Personal Access Token
read -sp "Enter Personal Access Token (PAT): " PAT
echo ""
if [[ -z "$PAT" ]]; then
    error_log "Personal Access Token is required"
    exit 1
fi

# Branch name
read -p "Enter Branch name (default: main): " BRANCH
BRANCH=${BRANCH:-main}

# SSH Username
read -p "Enter SSH Username: " SSH_USER
if [[ -z "$SSH_USER" ]]; then
    error_log "SSH Username is required"
    exit 1
fi

# Server IP
read -p "Enter Server IP Address: " SERVER_IP
if [[ -z "$SERVER_IP" ]]; then
    error_log "Server IP is required"
    exit 1
fi

# SSH Key Path
read -p "Enter SSH Key Path: " SSH_KEY
if [[ ! -f "$SSH_KEY" ]]; then
    error_log "SSH key file not found at: $SSH_KEY"
    exit 1
fi

# Application Port
read -p "Enter Application Port: " APP_PORT
if [[ -z "$APP_PORT" ]]; then
    error_log "Application port is required"
    exit 1
fi

log "✅ All parameters collected successfully"

#########################################
# PHASE 2: CLONE REPOSITORY
#########################################

log "📥 Cloning repository from GitHub..."

# Extract repository name
REPO_NAME=$(basename "$REPO_URL" .git)

# Create authenticated URL
if [[ "$REPO_URL" == https://* ]]; then
    AUTH_URL=$(echo "$REPO_URL" | sed "s#https://#https://$PAT@#")
else
    error_log "Only HTTPS repository URLs are supported"
    exit 1
fi

# Clone or update repository
if [ -d "$REPO_NAME" ]; then
    log "Repository exists. Pulling latest changes..."
    cd "$REPO_NAME"
    git fetch origin
    git checkout "$BRANCH"
    git pull origin "$BRANCH"
else
    log "Cloning repository..."
    git clone -b "$BRANCH" "$AUTH_URL" "$REPO_NAME"
    cd "$REPO_NAME"
fi

log "✅ Repository cloned successfully"

#########################################
# PHASE 3: VALIDATE PROJECT
#########################################

log "🔍 Validating project structure..."

if [[ ! -f "Dockerfile" && ! -f "docker-compose.yml" ]]; then
    error_log "No Dockerfile or docker-compose.yml found in repository"
    exit 1
fi

if [[ -f "Dockerfile" ]]; then
    log "✅ Dockerfile found"
    DEPLOY_TYPE="dockerfile"
elif [[ -f "docker-compose.yml" ]]; then
    log "✅ docker-compose.yml found"
    DEPLOY_TYPE="compose"
fi

#########################################
# PHASE 4: TEST SSH CONNECTION
#########################################

log "🔌 Testing SSH connection to remote server..."

# Test SSH connection
if ssh -i "$SSH_KEY" -o ConnectTimeout=10 -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" "echo 'SSH connection successful'" >> "$LOG_FILE" 2>&1; then
    log "✅ SSH connection established"
else
    error_log "Cannot connect to server. Check IP, username, and SSH key"
    exit 1
fi

#########################################
# PHASE 5: PREPARE REMOTE SERVER
#########################################

log "🛠️  Preparing remote server environment..."

ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" bash <<'ENDSSH'
set -e

echo "📦 Updating system packages..."
sudo apt-get update -y >> /tmp/deploy.log 2>&1

echo "🐳 Checking Docker installation..."
if ! command -v docker &> /dev/null; then
    echo "Installing Docker..."
    curl -fsSL https://get.docker.com | sudo sh >> /tmp/deploy.log 2>&1
    sudo usermod -aG docker $USER
    echo "✅ Docker installed"
else
    echo "✅ Docker already installed"
fi

echo "🔧 Checking Docker Compose installation..."
if ! command -v docker-compose &> /dev/null; then
    echo "Installing Docker Compose..."
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    echo "✅ Docker Compose installed"
else
    echo "✅ Docker Compose already installed"
fi

echo "🌐 Checking Nginx installation..."
if ! command -v nginx &> /dev/null; then
    echo "Installing Nginx..."
    sudo apt-get install -y nginx >> /tmp/deploy.log 2>&1
    echo "✅ Nginx installed"
else
    echo "✅ Nginx already installed"
fi

echo "🚀 Enabling and starting services..."
sudo systemctl enable docker >> /tmp/deploy.log 2>&1 || true
sudo systemctl start docker >> /tmp/deploy.log 2>&1 || true
sudo systemctl enable nginx >> /tmp/deploy.log 2>&1 || true
sudo systemctl start nginx >> /tmp/deploy.log 2>&1 || true

echo "📊 Verifying installations..."
docker --version
docker-compose --version
nginx -v

echo "✅ Remote environment prepared successfully"
ENDSSH

log "✅ Remote server prepared"

#########################################
# PHASE 6: TRANSFER FILES
#########################################

log "📤 Transferring application files to server..."

# Create app directory on remote server
ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" "mkdir -p ~/app"

# Transfer files using rsync or scp
if command -v rsync &> /dev/null; then
    log "Using rsync for file transfer..."
    rsync -avz -e "ssh -i $SSH_KEY -o StrictHostKeyChecking=no" \
        --exclude '.git' \
        --exclude 'node_modules' \
        --exclude '*.log' \
        ./ "$SSH_USER@$SERVER_IP:~/app/" >> "$LOG_FILE" 2>&1
else
    log "Using scp for file transfer..."
    scp -i "$SSH_KEY" -o StrictHostKeyChecking=no -r ./* "$SSH_USER@$SERVER_IP:~/app/" >> "$LOG_FILE" 2>&1
fi

log "✅ Files transferred successfully"

#########################################
# PHASE 7: DEPLOY APPLICATION
#########################################

log "🐳 Deploying Dockerized application..."

ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" bash <<ENDSSH
set -e
cd ~/app

echo "🛑 Stopping existing containers..."
docker stop myapp 2>/dev/null || true
docker rm myapp 2>/dev/null || true

echo "🏗️  Building Docker image..."
docker build -t myapp:latest . 

echo "▶️  Starting new container..."
docker run -d \
    --name myapp \
    --restart unless-stopped \
    -p $APP_PORT:$APP_PORT \
    myapp:latest

echo "⏳ Waiting for container to start..."
sleep 5

echo "🔍 Checking container status..."
if docker ps | grep -q myapp; then
    echo "✅ Container is running"
    docker ps | grep myapp
else
    echo "❌ Container failed to start"
    docker logs myapp
    exit 1
fi

echo "✅ Application deployed successfully"
ENDSSH

log "✅ Application deployed"

#########################################
# PHASE 8: CONFIGURE NGINX
#########################################

log "🌐 Configuring Nginx reverse proxy..."

ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" bash <<ENDSSH
set -e

echo "📝 Creating Nginx configuration..."
sudo tee /etc/nginx/sites-available/myapp > /dev/null <<'NGINX_CONFIG'
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://localhost:$APP_PORT;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
    }
}
NGINX_CONFIG

echo "🔗 Enabling site configuration..."
sudo ln -sf /etc/nginx/sites-available/myapp /etc/nginx/sites-enabled/myapp
sudo rm -f /etc/nginx/sites-enabled/default

echo "✅ Testing Nginx configuration..."
sudo nginx -t

echo "🔄 Reloading Nginx..."
sudo systemctl reload nginx

echo "✅ Nginx configured successfully"
ENDSSH

log "✅ Nginx configured"

#########################################
# PHASE 9: VALIDATE DEPLOYMENT
#########################################

log "🔍 Validating deployment..."

# Test from remote server
ssh -i "$SSH_KEY" -o StrictHostKeyChecking=no "$SSH_USER@$SERVER_IP" bash <<'ENDSSH'
set -e

echo "Checking Docker service..."
if ! sudo systemctl is-active --quiet docker; then
    echo "❌ Docker service is not running"
    exit 1
fi

echo "Checking container health..."
if ! docker ps | grep -q myapp; then
    echo "❌ Application container is not running"
    docker ps -a | grep myapp
    exit 1
fi

echo "Checking Nginx service..."
if ! sudo systemctl is-active --quiet nginx; then
    echo "❌ Nginx service is not running"
    exit 1
fi

echo "Testing local endpoint..."
if curl -f http://localhost:80 > /dev/null 2>&1; then
    echo "✅ Application responding on port 80"
else
    echo "⚠️  Application not responding on port 80"
fi

echo "✅ All services validated"
ENDSSH

# Test from external network
log "Testing external accessibility..."
sleep 3
if curl -f -m 10 "http://$SERVER_IP" > /dev/null 2>&1; then
    log "✅ Application is accessible from internet"
else
    log "⚠️  Warning: Cannot access from external network. Check firewall settings."
fi

log "✅ Deployment validation complete"

#########################################
# FINAL SUCCESS MESSAGE
#########################################

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                                                            ║"
echo "║          ✅ DEPLOYMENT SUCCESSFUL! ✅                      ║"
echo "║                                                            ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "📊 Deployment Summary:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🌐 Application URL:    http://$SERVER_IP"
echo "🐳 Container Name:     myapp"
echo "📝 Log File:           $LOG_FILE"
echo "🔧 Application Port:   $APP_PORT"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📚 Useful Commands:"
echo "  View logs:           tail -f $LOG_FILE"
echo "  Redeploy:            ./deploy.sh"
echo "  Cleanup:             ./deploy.sh --cleanup"
echo "  Check container:     ssh -i $SSH_KEY $SSH_USER@$SERVER_IP 'docker ps'"
echo ""
log "🎉 Deployment completed successfully!"