#!/bin/bash

################################################################################
# AI Server Installation Script
# For Ubuntu 22.04 LTS on Proxmox VM with NVIDIA P106-100 GPU
# NVIDIA Driver 535 + CUDA + AI Tools
################################################################################

set -e

LOG_FILE="/var/log/ai-server-install.log"
NVIDIA_DRIVER_VERSION="535"
CUDA_VERSION="12.2"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

################################################################################
# Logging Function
################################################################################

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

################################################################################
# Check if running as root
################################################################################

if [[ $EUID -ne 0 ]]; then
   error "This script must be run as root (use sudo)"
fi

################################################################################
# Check if running on Ubuntu 22.04
################################################################################

check_os() {
    log "Checking operating system..."
    
    if [[ ! -f /etc/os-release ]]; then
        error "Cannot determine OS version"
    fi
    
    . /etc/os-release
    
    if [[ "$ID" != "ubuntu" ]]; then
        error "This script is designed for Ubuntu only"
    fi
    
    if [[ "$VERSION_ID" != "22.04" ]]; then
        warning "This script is optimized for Ubuntu 22.04, current version: $VERSION_ID"
        read -p "Continue anyway? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
    
    log "OS check passed: Ubuntu $VERSION_ID"
}

################################################################################
# System Update
################################################################################

update_system() {
    log "Updating system packages..."
    apt update -y >> "$LOG_FILE" 2>&1
    apt upgrade -y >> "$LOG_FILE" 2>&1
    apt dist-upgrade -y >> "$LOG_FILE" 2>&1
    log "System update completed"
}

################################################################################
# Install Dependencies
################################################################################

install_dependencies() {
    log "Installing required dependencies..."
    
    apt install -y \
        build-essential \
        dkms \
        linux-headers-$(uname -r) \
        wget \
        curl \
        git \
        vim \
        htop \
        iotop \
        python3 \
        python3-pip \
        python3-venv \
        software-properties-common \
        apt-transport-https \
        ca-certificates \
        gnupg \
        lsb-release \
        net-tools \
        ufw \
        cpufrequtils \
        >> "$LOG_FILE" 2>&1
    
    log "Dependencies installed successfully"
}

################################################################################
# Remove Existing NVIDIA Drivers
################################################################################

remove_old_nvidia() {
    log "Removing old NVIDIA drivers if any..."
    
    apt remove --purge '^nvidia-.*' -y >> "$LOG_FILE" 2>&1 || true
    apt remove --purge '^libnvidia-.*' -y >> "$LOG_FILE" 2>&1 || true
    apt autoremove -y >> "$LOG_FILE" 2>&1
    
    log "Old NVIDIA drivers removed"
}

################################################################################
# Blacklist Nouveau Driver
################################################################################

blacklist_nouveau() {
    log "Blacklisting nouveau driver..."
    
    cat > /etc/modprobe.d/blacklist-nouveau.conf << EOF
blacklist nouveau
options nouveau modeset=0
EOF
    
    update-initramfs -u >> "$LOG_FILE" 2>&1
    
    log "Nouveau driver blacklisted"
}

################################################################################
# Install NVIDIA Driver 535
################################################################################

install_nvidia_driver() {
    log "Installing NVIDIA driver $NVIDIA_DRIVER_VERSION..."
    
    # Add NVIDIA PPA
    add-apt-repository ppa:graphics-drivers/ppa -y >> "$LOG_FILE" 2>&1
    apt update -y >> "$LOG_FILE" 2>&1
    
    # Install NVIDIA driver
    apt install -y \
        nvidia-driver-${NVIDIA_DRIVER_VERSION} \
        nvidia-dkms-${NVIDIA_DRIVER_VERSION} \
        nvidia-utils-${NVIDIA_DRIVER_VERSION} \
        >> "$LOG_FILE" 2>&1
    
    log "NVIDIA driver installed successfully"
}

################################################################################
# Install CUDA Toolkit
################################################################################

install_cuda() {
    log "Installing CUDA Toolkit ${CUDA_VERSION}..."
    
    # Download CUDA repository pin
    wget -q https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2204/x86_64/cuda-ubuntu2204.pin
    mv cuda-ubuntu2204.pin /etc/apt/preferences.d/cuda-repository-pin-600
    
    # Download and install CUDA repository
    CUDA_REPO_PKG="cuda-repo-ubuntu2204-12-2-local_12.2.0-535.54.03-1_amd64.deb"
    
    if [[ ! -f "/tmp/${CUDA_REPO_PKG}" ]]; then
        log "Downloading CUDA repository package..."
        wget -q -P /tmp https://developer.download.nvidia.com/compute/cuda/12.2.0/local_installers/${CUDA_REPO_PKG}
    fi
    
    dpkg -i /tmp/${CUDA_REPO_PKG} >> "$LOG_FILE" 2>&1
    cp /var/cuda-repo-ubuntu2204-12-2-local/cuda-*-keyring.gpg /usr/share/keyrings/ 2>/dev/null || true
    
    apt update -y >> "$LOG_FILE" 2>&1
    apt install -y cuda-toolkit-12-2 >> "$LOG_FILE" 2>&1
    
    # Add CUDA to PATH
    if ! grep -q "cuda-12.2" /etc/environment; then
        echo 'export PATH=/usr/local/cuda-12.2/bin:$PATH' >> /etc/environment
        echo 'export LD_LIBRARY_PATH=/usr/local/cuda-12.2/lib64:$LD_LIBRARY_PATH' >> /etc/environment
    fi
    
    log "CUDA Toolkit installed successfully"
}

################################################################################
# Install Monitoring Tools
################################################################################

install_monitoring_tools() {
    log "Installing monitoring tools..."
    
    # Install nvtop
    apt install -y nvtop >> "$LOG_FILE" 2>&1
    
    # htop should already be installed, ensure it
    apt install -y htop >> "$LOG_FILE" 2>&1
    
    log "Monitoring tools installed (nvidia-smi, nvtop, htop)"
}

################################################################################
# Install Python AI Libraries
################################################################################

install_python_libraries() {
    log "Installing Python AI libraries..."
    
    local USER_HOME=$(eval echo ~${SUDO_USER})
    
    # Create virtual environment as the regular user
    if [[ -n "$SUDO_USER" ]]; then
        sudo -u $SUDO_USER python3 -m venv ${USER_HOME}/ai-env
        
        # Install PyTorch and common libraries
        sudo -u $SUDO_USER bash << EOF
source ${USER_HOME}/ai-env/bin/activate
pip install --upgrade pip >> "$LOG_FILE" 2>&1
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118 >> "$LOG_FILE" 2>&1
pip install transformers accelerate bitsandbytes >> "$LOG_FILE" 2>&1
pip install numpy pandas scikit-learn >> "$LOG_FILE" 2>&1
pip install jupyter notebook >> "$LOG_FILE" 2>&1
deactivate
EOF
        
        log "Python libraries installed in ${USER_HOME}/ai-env"
    else
        warning "SUDO_USER not set, skipping Python virtual environment setup"
    fi
}

################################################################################
# Install Ollama
################################################################################

install_ollama() {
    log "Installing Ollama..."
    
    curl -fsSL https://ollama.com/install.sh | sh >> "$LOG_FILE" 2>&1
    
    # Start and enable Ollama service
    systemctl start ollama
    systemctl enable ollama
    
    log "Ollama installed and started"
}

################################################################################
# Configure Firewall
################################################################################

configure_firewall() {
    log "Configuring firewall..."
    
    # Allow SSH
    ufw allow 22/tcp >> "$LOG_FILE" 2>&1
    
    # Allow Ollama
    ufw allow 11434/tcp >> "$LOG_FILE" 2>&1
    
    # Enable firewall
    ufw --force enable >> "$LOG_FILE" 2>&1
    
    log "Firewall configured"
}

################################################################################
# Performance Optimization
################################################################################

optimize_performance() {
    log "Applying performance optimizations..."
    
    # Disable unnecessary services
    systemctl disable snapd >> "$LOG_FILE" 2>&1 || true
    systemctl disable cups >> "$LOG_FILE" 2>&1 || true
    systemctl disable bluetooth >> "$LOG_FILE" 2>&1 || true
    
    # Set CPU governor to performance
    echo "GOVERNOR=performance" > /etc/default/cpufrequtils
    
    log "Performance optimizations applied"
}

################################################################################
# Create Monitoring Script
################################################################################

create_monitoring_script() {
    log "Creating monitoring script..."
    
    cat > /usr/local/bin/ai-monitor << 'EOF'
#!/bin/bash

echo "=========================================="
echo "AI Server Monitoring Dashboard"
echo "=========================================="
echo ""

echo "--- GPU Status ---"
nvidia-smi --query-gpu=index,name,temperature.gpu,utilization.gpu,utilization.memory,memory.used,memory.total --format=csv,noheader,nounits

echo ""
echo "--- CPU Status ---"
top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print "CPU Usage: " 100 - $1"%"}'

echo ""
echo "--- Memory Status ---"
free -h | grep Mem | awk '{print "Memory: " $3 " / " $2 " (" $3/$2*100 "%)"}'

echo ""
echo "--- Disk Status ---"
df -h | grep -E '^/dev/' | awk '{print $1 ": " $3 " / " $2 " (" $5 ")"}'

echo ""
echo "=========================================="
EOF
    
    chmod +x /usr/local/bin/ai-monitor
    
    log "Monitoring script created at /usr/local/bin/ai-monitor"
}

################################################################################
# Create Update Script
################################################################################

create_update_script() {
    log "Creating update script..."
    
    cat > /usr/local/bin/ai-update << 'EOF'
#!/bin/bash

echo "Updating AI Server..."

# Update system packages
sudo apt update
sudo apt upgrade -y
sudo apt autoremove -y
sudo apt autoclean

# Update pip packages in virtual environment
if [[ -d ~/ai-env ]]; then
    source ~/ai-env/bin/activate
    pip install --upgrade pip
    pip list --outdated --format=freeze | cut -d = -f 1 | xargs -n1 pip install -U
    deactivate
fi

echo "Update completed!"
EOF
    
    chmod +x /usr/local/bin/ai-update
    
    log "Update script created at /usr/local/bin/ai-update"
}

################################################################################
# Generate System Report
################################################################################

generate_report() {
    log "Generating installation report..."
    
    REPORT_FILE="/root/ai-server-report.txt"
    
    cat > "$REPORT_FILE" << EOF
================================================================================
AI Server Installation Report
Generated: $(date)
================================================================================

SYSTEM INFORMATION:
-------------------
OS: $(lsb_release -d | cut -f2)
Kernel: $(uname -r)
Hostname: $(hostname)

HARDWARE:
---------
CPU: $(lscpu | grep "Model name" | cut -d: -f2 | xargs)
CPU Cores: $(nproc)
RAM: $(free -h | grep Mem | awk '{print $2}')

NVIDIA DRIVER:
--------------
Driver Version: $(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null || echo "Not loaded yet")

INSTALLED PACKAGES:
-------------------
NVIDIA Driver: $(dpkg -l | grep nvidia-driver | awk '{print $2, $3}')
CUDA Toolkit: $(dpkg -l | grep cuda-toolkit | awk '{print $2, $3}')
Python: $(python3 --version)
Ollama: $(systemctl is-active ollama)

AVAILABLE COMMANDS:
-------------------
- nvidia-smi      : GPU monitoring
- nvtop           : Interactive GPU monitor
- htop            : System monitor
- ai-monitor      : Custom monitoring dashboard
- ai-update       : Update system and packages
- ollama          : LLM management

NEXT STEPS:
-----------
1. Reboot the system: sudo reboot
2. After reboot, verify GPU: nvidia-smi
3. Test Ollama: ollama pull llama2:7b
4. Activate Python env: source ~/ai-env/bin/activate

NOTES:
------
- Log file: $LOG_FILE
- Python virtual env: ~/ai-env
- Firewall: UFW enabled (SSH and Ollama ports open)

================================================================================
EOF
    
    cat "$REPORT_FILE"
    log "Report saved to $REPORT_FILE"
}

################################################################################
# Main Installation Process
################################################################################

main() {
    log "Starting AI Server installation..."
    log "Installation log: $LOG_FILE"
    
    check_os
    update_system
    install_dependencies
    remove_old_nvidia
    blacklist_nouveau
    install_nvidia_driver
    install_cuda
    install_monitoring_tools
    install_python_libraries
    install_ollama
    configure_firewall
    optimize_performance
    create_monitoring_script
    create_update_script
    generate_report
    
    log "Installation completed successfully!"
    echo ""
    echo -e "${GREEN}=========================================="
    echo "Installation Complete!"
    echo "==========================================${NC}"
    echo ""
    echo -e "${YELLOW}IMPORTANT: System reboot is required${NC}"
    echo ""
    echo "After reboot, verify installation with:"
    echo "  - nvidia-smi"
    echo "  - ai-monitor"
    echo "  - ollama run llama2:7b"
    echo ""
    read -p "Reboot now? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        log "Rebooting system..."
        reboot
    else
        log "Please reboot manually when ready"
    fi
}

################################################################################
# Execute Main Function
################################################################################

main "$@"
