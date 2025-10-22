# Automated Deployment Script - DevOps Stage 1

## 📋 Overview
This is a production-grade Bash script that automates the complete deployment pipeline for Dockerized applications on remote Linux servers.

## 🎯 Features
- ✅ Automated Docker & Docker Compose installation
- ✅ Nginx reverse proxy configuration
- ✅ Zero-downtime deployments
- ✅ Comprehensive error handling and logging
- ✅ Idempotent operations (safe to re-run)
- ✅ SSH-based remote deployment
- ✅ Automatic service health checks
- ✅ Cleanup functionality

## 📦 Prerequisites
- Local machine with Bash shell (Linux, macOS, or Windows WSL/Git Bash)
- Git installed locally
- Remote Linux server (Ubuntu 20.04+ recommended)
- SSH key for server access
- GitHub repository with Dockerfile or docker-compose.yml
- GitHub Personal Access Token (PAT)

## 🚀 Usage

### Basic Deployment
```bash
chmod +x deploy.sh
./deploy.sh
```

Follow the interactive prompts to enter:
- Git repository URL
- Personal Access Token
- Branch name (default: main)
- SSH username
- Server IP address
- SSH key path
- Application port

### Cleanup
To remove all deployed resources:
```bash
./deploy.sh --cleanup
```

## 📝 What the Script Does

### Phase 1: Input Collection
- Collects and validates all deployment parameters
- Ensures required information is provided

### Phase 2: Repository Management
- Clones repository from GitHub using PAT authentication
- Pulls latest changes if repository already exists
- Switches to specified branch

### Phase 3: Project Validation
- Verifies presence of Dockerfile or docker-compose.yml
- Validates project structure

### Phase 4: SSH Connection
- Tests connectivity to remote server
- Validates SSH credentials

### Phase 5: Server Preparation
- Updates system packages
- Installs Docker and Docker Compose if needed
- Installs and configures Nginx
- Enables and starts all services

### Phase 6: File Transfer
- Transfers application files to remote server
- Excludes unnecessary files (.git, node_modules, logs)

### Phase 7: Application Deployment
- Stops existing containers gracefully
- Builds new Docker image
- Runs container with proper configuration
- Validates container health

### Phase 8: Nginx Configuration
- Creates reverse proxy configuration
- Routes port 80 traffic to application
- Tests and reloads Nginx

### Phase 9: Validation
- Checks Docker service status
- Verifies container is running
- Confirms Nginx is operational
- Tests application endpoints
- Validates external accessibility

## 📊 Logging
All operations are logged to timestamped files:
```
deploy_YYYYMMDD_HHMMSS.log
```

View logs in real-time:
```bash
tail -f deploy_*.log
```

## 🔒 Security Features
- Secure PAT handling (masked input)
- SSH key authentication
- No hardcoded credentials
- Automatic cleanup of sensitive data

## 🔄 Idempotency
The script can be safely run multiple times:
- Existing containers are gracefully replaced
- Configurations are updated, not duplicated
- No resource conflicts

## ⚙️ Remote Server Requirements
- Ubuntu 20.04 LTS or newer (recommended)
- Minimum 1GB RAM
- SSH access enabled
- Ports 22, 80, and application port open in firewall

## 🐛 Troubleshooting

### Permission Denied (SSH)
```bash
chmod 400 /path/to/ssh-key.pem
```

### Container Won't Start
Check logs:
```bash
ssh -i key.pem user@server 'docker logs myapp'
```

### Can't Access Application
Check firewall:
```bash
ssh -i key.pem user@server 'sudo ufw status'
```

Allow HTTP:
```bash
ssh -i key.pem user@server 'sudo ufw allow 80/tcp'
```

## 📚 Useful Commands

### Check deployment status:
```bash
ssh -i your-key.pem user@server 'docker ps'
```

### View application logs:
```bash
ssh -i your-key.pem user@server 'docker logs -f myapp'
```

### Restart application:
```bash
ssh -i your-key.pem user@server 'docker restart myapp'
```

### Check Nginx status:
```bash
ssh -i your-key.pem user@server 'sudo systemctl status nginx'
```

## 🎓 HNG Internship - Stage 1
This project is part of the HNG DevOps Internship Stage 1 assessment.

**Author:** [Your Name]  
**Track:** DevOps  
**Stage:** 1

## 🔗 Resources
- [HNG Internship](https://hng.tech/internship)
- [HNG Premium](https://hng.tech/premium)
- [HNG Hire](https://hng.tech/hire)

## 📄 License
MIT License - Feel free to use and modify

## 🤝 Contributing
This is an assessment project, but feedback is welcome!

---

**Made with ❤️ for HNG DevOps Internship**