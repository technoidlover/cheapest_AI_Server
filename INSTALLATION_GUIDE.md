# AI Server Installation Guide

## System Specifications

### Hardware Configuration
- **CPU**: 2x Intel Xeon E5-2676 v3 (24 cores total)
- **RAM**: 96GB DDR4 ECC
- **GPU**: 5x NVIDIA P106-100 (Mining Edition)
- **Storage**: 3x 2TB SSD
- **Hypervisor**: Proxmox VE

### VM Configuration (Per Instance)
- **OS**: Ubuntu 22.04.5 LTS
- **CPU**: 3 vCPUs
- **RAM**: 8GB
- **GPU**: 1x NVIDIA P106-100 (PCIe Passthrough)
- **Storage**: Allocated from SSD pool

## Prerequisites

### Proxmox Host Configuration

1. **Enable IOMMU for GPU Passthrough**
   
   Edit GRUB configuration:
   ```bash
   nano /etc/default/grub
   ```
   
   For Intel CPUs, modify the GRUB_CMDLINE_LINUX_DEFAULT line:
   ```
   GRUB_CMDLINE_LINUX_DEFAULT="quiet intel_iommu=on iommu=pt pcie_acs_override=downstream,multifunction video=efifb:off"
   ```
   
   Update GRUB and reboot:
   ```bash
   update-grub
   reboot
   ```

2. **Load VFIO Modules**
   
   Add required modules:
   ```bash
   echo "vfio" >> /etc/modules
   echo "vfio_iommu_type1" >> /etc/modules
   echo "vfio_pci" >> /etc/modules
   echo "vfio_virqfd" >> /etc/modules
   ```

3. **Blacklist Nouveau Driver**
   
   Create blacklist file:
   ```bash
   echo "blacklist nouveau" >> /etc/modprobe.d/blacklist.conf
   echo "options nouveau modeset=0" >> /etc/modprobe.d/blacklist.conf
   ```

4. **Identify GPU PCI IDs**
   
   ```bash
   lspci -nn | grep NVIDIA
   ```
   
   Example output:
   ```
   01:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [10de:1c07]
   02:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [10de:1c07]
   ...
   ```

5. **Bind GPUs to VFIO**
   
   Create configuration file:
   ```bash
   echo "options vfio-pci ids=10de:1c07 disable_vga=1" > /etc/modprobe.d/vfio.conf
   ```
   
   Update initramfs:
   ```bash
   update-initramfs -u -k all
   reboot
   ```

6. **Create VMs with GPU Passthrough**
   
   For each VM, add the GPU via Proxmox GUI:
   - Hardware > Add > PCI Device
   - Select the GPU
   - Enable "All Functions"
   - Enable "Primary GPU" (optional)
   - Machine type: q35
   - BIOS: OVMF (UEFI)

## Ubuntu VM Installation Steps

### 1. System Update and Upgrade

```bash
sudo apt update && sudo apt upgrade -y
sudo apt dist-upgrade -y
```

### 2. Install Required Dependencies

```bash
sudo apt install -y build-essential dkms linux-headers-$(uname -r)
sudo apt install -y wget curl git vim htop
sudo apt install -y python3 python3-pip python3-venv
sudo apt install -y software-properties-common
```

### 3. Install NVIDIA Driver 535

```bash
# Remove any existing NVIDIA drivers
sudo apt remove --purge '^nvidia-.*' -y
sudo apt autoremove -y

# Add NVIDIA driver repository
sudo add-apt-repository ppa:graphics-drivers/ppa -y
sudo apt update

# Install NVIDIA driver 535
sudo apt install -y nvidia-driver-535 nvidia-dkms-535

# Reboot to load the driver
sudo reboot
```

### 4. Verify NVIDIA Driver Installation

After reboot:
```bash
nvidia-smi
```

Expected output should show:
- Driver Version: 535.xx.xx
- CUDA Version: 12.2
- GPU: NVIDIA P106-100

### 5. Install CUDA Toolkit (Optional)

```bash
wget https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2204/x86_64/cuda-ubuntu2204.pin
sudo mv cuda-ubuntu2204.pin /etc/apt/preferences.d/cuda-repository-pin-600
wget https://developer.download.nvidia.com/compute/cuda/12.2.0/local_installers/cuda-repo-ubuntu2204-12-2-local_12.2.0-535.54.03-1_amd64.deb
sudo dpkg -i cuda-repo-ubuntu2204-12-2-local_12.2.0-535.54.03-1_amd64.deb
sudo cp /var/cuda-repo-ubuntu2204-12-2-local/cuda-*-keyring.gpg /usr/share/keyrings/
sudo apt update
sudo apt install -y cuda-toolkit-12-2
```

Add to ~/.bashrc:
```bash
echo 'export PATH=/usr/local/cuda-12.2/bin:$PATH' >> ~/.bashrc
echo 'export LD_LIBRARY_PATH=/usr/local/cuda-12.2/lib64:$LD_LIBRARY_PATH' >> ~/.bashrc
source ~/.bashrc
```

### 6. Install Monitoring Tools

```bash
# Install nvtop
sudo apt install -y nvtop

# htop is usually pre-installed, if not:
sudo apt install -y htop

# Test monitoring tools
nvidia-smi
nvtop
htop
```

### 7. Install Python Dependencies for AI/ML

```bash
# Create virtual environment
python3 -m venv ~/ai-env
source ~/ai-env/bin/activate

# Install PyTorch with CUDA support
pip install --upgrade pip
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118

# Install common AI libraries
pip install transformers accelerate bitsandbytes
pip install numpy pandas scikit-learn
pip install jupyter notebook
```

### 8. Install Ollama for Llama Models

```bash
# Download and install Ollama
curl -fsSL https://ollama.com/install.sh | sh

# Start Ollama service
sudo systemctl start ollama
sudo systemctl enable ollama

# Test with a small model
ollama pull llama2:7b
ollama run llama2:7b
```

### 9. Install Text Generation Web UI (Optional)

```bash
cd ~
git clone https://github.com/oobabooga/text-generation-webui
cd text-generation-webui
pip install -r requirements.txt

# Start the web UI
python server.py --listen --api
```

## Performance Optimization

### 1. Disable Unnecessary Services

```bash
sudo systemctl disable snapd
sudo systemctl disable cups
sudo systemctl disable bluetooth
```

### 2. Set GPU Performance Mode

```bash
# Maximum performance mode
sudo nvidia-smi -pm 1
sudo nvidia-smi -pl 120  # Set power limit (adjust as needed)
```

### 3. CPU Governor Settings

```bash
# Install cpufrequtils
sudo apt install -y cpufrequtils

# Set to performance mode
sudo cpufreq-set -r -g performance
```

## Monitoring and Maintenance

### Regular Monitoring Commands

```bash
# GPU monitoring
nvidia-smi -l 1  # Update every second
nvtop            # Interactive GPU monitor

# System monitoring
htop             # CPU and memory
df -h            # Disk space
iostat -x 1      # Disk I/O

# Temperature monitoring
watch -n 1 'nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader'
```

### System Maintenance

```bash
# Update system regularly
sudo apt update && sudo apt upgrade -y

# Clean package cache
sudo apt autoremove -y
sudo apt autoclean

# Check disk space
sudo du -sh /* | sort -h

# Check logs for errors
sudo journalctl -p err -b
```

## Troubleshooting

### GPU Not Detected

1. Check if GPU is bound to VFIO:
   ```bash
   lspci -k | grep -A 3 NVIDIA
   ```
   Should show "Kernel driver in use: vfio-pci" on Proxmox host

2. Verify VM configuration:
   ```bash
   dmesg | grep -i nvidia
   ```

3. Reinstall driver:
   ```bash
   sudo apt remove --purge '^nvidia-.*' -y
   sudo apt autoremove -y
   sudo apt install -y nvidia-driver-535
   sudo reboot
   ```

### NVIDIA Driver Not Loading

1. Check if nouveau is blacklisted:
   ```bash
   lsmod | grep nouveau
   ```
   Should return nothing

2. Rebuild initramfs:
   ```bash
   sudo update-initramfs -u
   sudo reboot
   ```

3. Check secure boot status:
   ```bash
   mokutil --sb-state
   ```
   If enabled, disable it in BIOS/UEFI

### Ollama Connection Issues

1. Check service status:
   ```bash
   sudo systemctl status ollama
   ```

2. Check logs:
   ```bash
   sudo journalctl -u ollama -f
   ```

3. Restart service:
   ```bash
   sudo systemctl restart ollama
   ```

### Performance Issues

1. Check GPU utilization:
   ```bash
   nvidia-smi dmon -s pucvmet
   ```

2. Check for throttling:
   ```bash
   nvidia-smi -q -d PERFORMANCE
   ```

3. Monitor system resources:
   ```bash
   htop
   iotop
   ```

## Security Recommendations

1. **Update SSH Configuration**
   ```bash
   sudo nano /etc/ssh/sshd_config
   ```
   Set: `PermitRootLogin no` and `PasswordAuthentication no`

2. **Configure Firewall**
   ```bash
   sudo apt install -y ufw
   sudo ufw allow 22/tcp
   sudo ufw allow 11434/tcp  # Ollama
   sudo ufw enable
   ```

3. **Regular Updates**
   ```bash
   sudo apt update && sudo apt upgrade -y
   ```

## Backup Strategy

1. **VM Snapshots on Proxmox**
   - Take snapshots before major updates
   - Keep at least 2 recent snapshots

2. **Configuration Backup**
   ```bash
   # Backup important configs
   tar -czf ~/backup-$(date +%Y%m%d).tar.gz \
     /etc/nvidia/ \
     ~/.bashrc \
     ~/ai-env/
   ```

3. **Model Storage**
   - Store models on shared NFS or separate storage
   - Regular backup of trained models

## Resource Allocation Strategy

### Per VM Recommendations:
- **Light Inference**: 2-3 vCPUs, 6-8GB RAM, 1 GPU
- **Training Small Models**: 4-6 vCPUs, 12-16GB RAM, 1 GPU
- **Production Inference**: 4-8 vCPUs, 16-24GB RAM, 1 GPU

### Total Server Capacity:
With 5 GPUs, you can run:
- 5 independent inference services
- 3 training VMs + 2 inference VMs
- 1 shared development VM + 4 production VMs

## Additional Resources

- NVIDIA Driver Documentation: https://docs.nvidia.com/datacenter/tesla/index.html
- Proxmox GPU Passthrough: https://pve.proxmox.com/wiki/PCI_Passthrough
- Ollama Documentation: https://github.com/ollama/ollama
- Ubuntu Server Guide: https://ubuntu.com/server/docs
