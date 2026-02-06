# Cheapest AI Server - Documentation

## Project Overview

This repository contains comprehensive documentation and automation scripts for building and configuring a cost-effective AI server using consumer-grade hardware. The server is designed to run multiple GPU-accelerated virtual machines for AI inference and training workloads.

## Hardware Specifications

### Server Configuration
- **CPU**: 2x Intel Xeon E5-2676 v3 (24 cores, 48 threads)
- **RAM**: 96GB DDR4 ECC
- **GPU**: 5x NVIDIA P106-100 (Mining Edition - 6GB VRAM each)
- **Storage**: 3x 2TB SSD
- **Hypervisor**: Proxmox VE
- **Network**: Gigabit Ethernet

### Virtual Machine Configuration
- **OS**: Ubuntu 22.04.5 LTS
- **vCPU**: 3 cores per VM (configurable)
- **RAM**: 8GB per VM (configurable)
- **GPU**: 1x NVIDIA P106-100 per VM (PCIe Passthrough)
- **Storage**: 100GB+ per VM

## Documentation Structure

### 1. INSTALLATION_GUIDE.md
Complete guide for installing and configuring Ubuntu VMs with NVIDIA drivers and AI tools.

**Contents:**
- System requirements and prerequisites
- Step-by-step Ubuntu installation
- NVIDIA Driver 535 installation
- CUDA Toolkit setup
- Python environment configuration
- Ollama installation for running Llama models
- Monitoring tools setup (nvidia-smi, nvtop, htop)
- Performance optimization
- Troubleshooting guide

### 2. PROXMOX_GPU_PASSTHROUGH.md
Detailed guide for configuring GPU passthrough in Proxmox VE.

**Contents:**
- BIOS/UEFI configuration
- IOMMU enablement
- VFIO driver setup
- GPU isolation and binding
- VM creation with proper settings
- Multiple GPU management
- Advanced configuration options
- Troubleshooting common issues

### 3. install.sh
Automated installation script for Ubuntu VM setup.

**Features:**
- Automatic system update
- NVIDIA Driver 535 installation
- CUDA Toolkit installation
- Python virtual environment setup
- PyTorch and AI libraries installation
- Ollama installation and configuration
- Monitoring tools installation
- Firewall configuration
- Performance optimization
- Automatic report generation

## Quick Start Guide

### For Proxmox Host

1. **Configure GPU Passthrough**:
   ```bash
   # Follow PROXMOX_GPU_PASSTHROUGH.md
   # Enable IOMMU in BIOS
   # Configure GRUB
   # Bind GPUs to VFIO
   ```

2. **Create Virtual Machines**:
   - Use Proxmox web interface
   - Machine type: q35
   - BIOS: OVMF (UEFI)
   - Assign GPU via PCI passthrough

3. **Install Ubuntu 22.04** on each VM

### For Ubuntu VMs

1. **Download Installation Script**:
   ```bash
   wget https://raw.githubusercontent.com/your-repo/cheapest_AI_Server/main/install.sh
   chmod +x install.sh
   ```

2. **Run Automated Installation**:
   ```bash
   sudo ./install.sh
   ```

3. **Reboot After Installation**:
   ```bash
   sudo reboot
   ```

4. **Verify Installation**:
   ```bash
   nvidia-smi
   ai-monitor
   ```

5. **Test with Ollama**:
   ```bash
   ollama pull llama2:7b
   ollama run llama2:7b
   ```

## Monitoring Tools

### nvidia-smi
Built-in NVIDIA monitoring tool for GPU status, temperature, memory usage, and utilization.

```bash
# Basic usage
nvidia-smi

# Continuous monitoring (updates every second)
nvidia-smi -l 1

# Query specific information
nvidia-smi --query-gpu=temperature.gpu,utilization.gpu,memory.used --format=csv
```

### nvtop
Interactive GPU monitoring tool with a user-friendly interface.

```bash
# Launch nvtop
nvtop
```

### htop
System resource monitor for CPU, memory, and process management.

```bash
# Launch htop
htop
```

### ai-monitor
Custom monitoring script that provides a comprehensive dashboard.

```bash
# Run custom monitoring dashboard
ai-monitor
```

## Key Features

### 1. Cost-Effective Hardware
- Uses affordable server-grade CPUs (Xeon E5 v3 series)
- NVIDIA P106-100 mining GPUs provide excellent performance per dollar
- Consumer-grade components keep costs low

### 2. GPU Passthrough
- Direct GPU access from VMs
- Near-native performance
- Full CUDA support
- No virtualization overhead for GPU workloads

### 3. Scalable Architecture
- 5 independent GPU-accelerated VMs
- Easy to scale by adding more GPUs
- Flexible resource allocation per VM

### 4. NVIDIA Driver 535
- Stable and tested driver version
- Full compatibility with P106-100 GPUs
- Required for running Llama models
- CUDA 12.2 support

### 5. Automated Setup
- One-command installation script
- Minimal manual configuration
- Consistent deployment across VMs
- Easy to replicate

### 6. Comprehensive Monitoring
- Multiple monitoring tools included
- Real-time GPU and system metrics
- Custom monitoring scripts
- Easy troubleshooting

## Software Stack

### Operating System
- Ubuntu 22.04.5 LTS (Kernel 5.15)
- Long-term support with security updates
- Excellent hardware compatibility

### GPU Drivers
- NVIDIA Driver 535.xx.xx
- CUDA Toolkit 12.2
- Full CUDA and cuDNN support

### Python Environment
- Python 3.10+
- PyTorch 2.x with CUDA support
- Transformers library
- Accelerate and bitsandbytes for optimization

### AI/ML Tools
- Ollama for running Llama models
- Support for various LLM models
- Jupyter Notebook for development
- Standard ML libraries (numpy, pandas, scikit-learn)

## Use Cases

### 1. AI Inference Services
- Deploy multiple inference endpoints
- Each VM runs dedicated models
- Load balancing across VMs
- High availability setup

### 2. Model Training
- Train small to medium-sized models
- Distributed training across GPUs
- Experiment with different architectures
- Cost-effective development environment

### 3. Development Environment
- Isolated development VMs
- Test different configurations
- Safe experimentation without affecting production
- Easy rollback with VM snapshots

### 4. API Services
- Host AI API endpoints
- Each VM serves specific models
- RESTful API with Ollama
- Easy scaling with additional VMs

### 5. Batch Processing
- Process large datasets
- Parallel GPU computation
- Automated workflows
- Scheduled batch jobs

## Resource Allocation Examples

### Configuration 1: Maximum VMs (5 VMs)
- 5 VMs with 1 GPU each
- 3 vCPUs, 16GB RAM per VM
- Best for multiple independent services

### Configuration 2: Balanced (3-4 VMs)
- 3-4 VMs with 1-2 GPUs each
- 4-6 vCPUs, 20-24GB RAM per VM
- Balance between capacity and performance

### Configuration 3: High Performance (2 VMs)
- 2 VMs with 2-3 GPUs each
- 8-10 vCPUs, 40GB RAM per VM
- Best for training large models

## Performance Characteristics

### NVIDIA P106-100 Specifications
- CUDA Cores: 1280
- Memory: 6GB GDDR5
- Memory Bandwidth: 192 GB/s
- TDP: 120W
- Architecture: Pascal (GP106)

### Expected Performance
- Small models (7B parameters): Excellent performance
- Medium models (13B parameters): Good performance
- Large models (70B+ parameters): Requires model quantization

### Inference Speed Examples
- Llama 2 7B: ~30-40 tokens/second
- Llama 2 13B: ~15-20 tokens/second (with quantization)
- Stable Diffusion: ~2-3 seconds per image (512x512)

## Maintenance

### Regular Updates
```bash
# Use the update script
ai-update

# Or manually
sudo apt update && sudo apt upgrade -y
```

### Monitoring Health
```bash
# Check GPU health
nvidia-smi

# Check system resources
htop

# Check disk space
df -h

# Check system logs
sudo journalctl -p err -b
```

### Backup Strategy
- Regular VM snapshots in Proxmox
- Configuration backup of critical files
- Model and data backup to external storage
- Document any custom modifications

## Troubleshooting

### Common Issues

1. **GPU Not Detected**
   - Verify VFIO binding on Proxmox host
   - Check VM configuration
   - Review PROXMOX_GPU_PASSTHROUGH.md

2. **Driver Installation Fails**
   - Disable secure boot
   - Check kernel headers
   - Review installation logs

3. **Poor Performance**
   - Verify GPU is not throttling
   - Check CPU governor settings
   - Ensure proper cooling

4. **Ollama Connection Issues**
   - Check service status
   - Verify firewall rules
   - Review service logs

For detailed troubleshooting, refer to INSTALLATION_GUIDE.md

## Support and Resources

### Official Documentation
- Proxmox Wiki: https://pve.proxmox.com/wiki/
- NVIDIA Developer: https://developer.nvidia.com/
- Ollama GitHub: https://github.com/ollama/ollama
- Ubuntu Server Guide: https://ubuntu.com/server/docs

### Community Resources
- Proxmox Forums: https://forum.proxmox.com/
- NVIDIA Developer Forums: https://forums.developer.nvidia.com/
- Reddit: r/homelab, r/LocalLLaMA

## Security Considerations

### Firewall Configuration
- UFW firewall enabled by default
- SSH and Ollama ports open
- Additional ports as needed

### Network Isolation
- Consider VLAN segmentation
- Separate management and data networks
- Implement access controls

### Regular Updates
- Keep system packages updated
- Monitor security advisories
- Apply patches promptly

## Future Enhancements

### Potential Improvements
- Add more GPUs for increased capacity
- Implement load balancing
- Set up monitoring dashboard (Grafana)
- Automated backup system
- Container orchestration (Docker/K8s)
- API gateway for unified access

## Contributing

Contributions are welcome! Please:
- Follow the existing documentation style
- Test configurations before submitting
- Update relevant documentation
- Provide clear descriptions

## License

This documentation is provided as-is for educational and informational purposes.

## Changelog

### Version 1.0 (February 2026)
- Initial documentation release
- Installation script with automation
- Proxmox GPU passthrough guide
- Comprehensive troubleshooting
- Monitoring tools integration

## Contact

For questions, issues, or contributions, please open an issue in the repository.

---

**Note**: This setup uses NVIDIA P106-100 mining edition GPUs. These GPUs lack display outputs but are fully functional for compute workloads. They provide excellent performance per dollar for AI and machine learning tasks.
