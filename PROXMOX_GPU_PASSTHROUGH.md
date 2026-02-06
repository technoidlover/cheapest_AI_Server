# Proxmox GPU Passthrough Configuration Guide

## Overview

This guide provides detailed instructions for configuring GPU passthrough on Proxmox VE to enable NVIDIA P106-100 GPUs in virtual machines. This configuration is essential for running AI workloads like Llama models in VMs.

## Hardware Requirements

- Intel CPU with VT-d support (Xeon E5-2676 v3 or similar)
- NVIDIA P106-100 GPUs (or compatible)
- IOMMU-capable motherboard
- Sufficient PCIe slots for all GPUs

## Step 1: Enable IOMMU in BIOS/UEFI

Before configuring Proxmox, ensure virtualization features are enabled in BIOS:

1. Boot into BIOS/UEFI settings (usually DEL, F2, or F12 during POST)
2. Enable the following options:
   - Intel VT-d (Virtualization Technology for Directed I/O)
   - Intel VT-x (Virtualization Technology)
   - Enable IOMMU
3. Save and exit BIOS

## Step 2: Configure GRUB for IOMMU

Edit the GRUB configuration file:

```bash
nano /etc/default/grub
```

Modify the `GRUB_CMDLINE_LINUX_DEFAULT` line:

For Intel CPUs:
```
GRUB_CMDLINE_LINUX_DEFAULT="quiet intel_iommu=on iommu=pt pcie_acs_override=downstream,multifunction video=efifb:off"
```

For AMD CPUs (if applicable):
```
GRUB_CMDLINE_LINUX_DEFAULT="quiet amd_iommu=on iommu=pt pcie_acs_override=downstream,multifunction video=efifb:off"
```

Parameter explanations:
- `intel_iommu=on` or `amd_iommu=on`: Enables IOMMU
- `iommu=pt`: Uses passthrough mode for better performance
- `pcie_acs_override=downstream,multifunction`: Allows PCIe devices to be separated into different IOMMU groups
- `video=efifb:off`: Disables EFI framebuffer (prevents conflicts)

Update GRUB and reboot:
```bash
update-grub
reboot
```

## Step 3: Verify IOMMU is Enabled

After reboot, verify IOMMU is working:

```bash
dmesg | grep -e DMAR -e IOMMU
```

Expected output should include:
```
DMAR: IOMMU enabled
```

Check IOMMU groups:
```bash
find /sys/kernel/iommu_groups/ -type l
```

## Step 4: Load VFIO Kernel Modules

Add required kernel modules to load at boot:

```bash
nano /etc/modules
```

Add the following lines:
```
vfio
vfio_iommu_type1
vfio_pci
vfio_virqfd
```

## Step 5: Identify GPU PCI IDs

List all NVIDIA devices:

```bash
lspci -nn | grep -i nvidia
```

Example output:
```
01:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [P106-100] [10de:1c07] (rev a1)
02:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [P106-100] [10de:1c07] (rev a1)
03:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [P106-100] [10de:1c07] (rev a1)
04:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [P106-100] [10de:1c07] (rev a1)
05:00.0 VGA compatible controller [0300]: NVIDIA Corporation GP106 [P106-100] [10de:1c07] (rev a1)
```

Note the device ID: `10de:1c07` (Vendor:Device)

## Step 6: Blacklist Nouveau and Bind to VFIO

Create blacklist configuration:

```bash
nano /etc/modprobe.d/blacklist.conf
```

Add:
```
blacklist nouveau
blacklist nvidia
blacklist nvidiafb
blacklist nvidia_drm
options nouveau modeset=0
```

Create VFIO configuration:

```bash
nano /etc/modprobe.d/vfio.conf
```

Add (replace with your GPU IDs):
```
options vfio-pci ids=10de:1c07 disable_vga=1
```

For multiple different GPU models, separate with commas:
```
options vfio-pci ids=10de:1c07,10de:1c08 disable_vga=1
```

## Step 7: Update Initramfs

Apply changes:

```bash
update-initramfs -u -k all
```

Reboot:
```bash
reboot
```

## Step 8: Verify VFIO Binding

After reboot, check if GPUs are bound to VFIO:

```bash
lspci -k | grep -A 3 -i nvidia
```

Expected output should show:
```
01:00.0 VGA compatible controller: NVIDIA Corporation GP106 [P106-100]
        Kernel driver in use: vfio-pci
        Kernel modules: nvidiafb, nouveau
```

Verify VFIO devices:
```bash
ls -l /dev/vfio/
```

Should show:
```
total 0
crw------- 1 root root 10, 196 Feb  6 10:00 vfio
crw------- 1 root root 510, 0  Feb  6 10:00 1
crw------- 1 root root 510, 1  Feb  6 10:00 2
...
```

## Step 9: Create VM with Correct Settings

### Using Proxmox Web Interface

1. **Create VM**:
   - Click "Create VM"
   - Name: Choose descriptive name (e.g., "ai-worker-01")
   - VM ID: Assign unique ID

2. **OS Settings**:
   - Guest OS: Linux
   - Version: 6.x - 2.6 Kernel

3. **System Settings**:
   - Graphics card: Default
   - Machine: q35
   - BIOS: OVMF (UEFI)
   - Add EFI Disk: Yes
   - SCSI Controller: VirtIO SCSI single

4. **Hard Disk**:
   - Bus/Device: SCSI 0
   - Storage: Select your SSD storage
   - Disk size: 100GB or more
   - Cache: Write back (for better performance)
   - Discard: Enable (for SSD TRIM support)

5. **CPU**:
   - Cores: 3-8 (depending on workload)
   - Type: host
   - Enable NUMA: Optional

6. **Memory**:
   - Memory: 8192MB (8GB) minimum
   - Ballooning Device: Disable for GPU VMs

7. **Network**:
   - Bridge: vmbr0
   - Model: VirtIO

### Using Command Line

Create VM configuration file `/etc/pve/qemu-server/<VMID>.conf`:

```
agent: 1
bios: ovmf
boot: order=scsi0;ide2;net0
cores: 3
cpu: host
efidisk0: local-lvm:vm-<VMID>-disk-0,efitype=4m,size=4M
ide2: local:iso/ubuntu-22.04.5-live-server-amd64.iso,media=cdrom
machine: q35
memory: 8192
meta: creation-qemu=9.2.0,ctime=1738000000
name: ai-worker-01
net0: virtio=XX:XX:XX:XX:XX:XX,bridge=vmbr0,firewall=1
numa: 0
ostype: l26
scsi0: local-lvm:vm-<VMID>-disk-1,discard=on,size=100G
scsihw: virtio-scsi-single
smbios1: uuid=XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX
sockets: 1
vmgenid: XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX
```

## Step 10: Add GPU to VM

### Using Web Interface

1. Select the VM
2. Go to "Hardware" tab
3. Click "Add" > "PCI Device"
4. Select your GPU from the dropdown
5. Configuration:
   - All Functions: Check (important for some GPUs)
   - Primary GPU: Uncheck (unless you want console output on GPU)
   - PCI-Express: Check (for better performance)
   - ROM-Bar: Check

### Using Command Line

Edit VM configuration:

```bash
nano /etc/pve/qemu-server/<VMID>.conf
```

Add GPU passthrough line:

```
hostpci0: 0000:01:00,pcie=1,x-vga=0
```

Format explanation:
- `hostpci0`: Device identifier (increment for multiple devices)
- `0000:01:00`: PCI address from `lspci`
- `pcie=1`: Enable PCIe passthrough
- `x-vga=0`: Not primary VGA (set to 1 if you want console output)

For multiple functions (audio, etc.):
```
hostpci0: 0000:01:00.0,pcie=1,x-vga=0
hostpci1: 0000:01:00.1,pcie=1
```

## Step 11: Install Ubuntu in VM

1. Start the VM
2. Install Ubuntu 22.04 LTS
3. Complete basic installation
4. Reboot VM

## Step 12: Configure VM for GPU Access

After Ubuntu installation, verify GPU is visible:

```bash
lspci | grep -i nvidia
```

Should show:
```
00:10.0 VGA compatible controller: NVIDIA Corporation GP106 [P106-100]
```

Verify PCI device:
```bash
lspci -v -s 00:10.0
```

## Step 13: Install NVIDIA Drivers in VM

Now run the installation script or follow manual installation:

```bash
sudo bash install.sh
```

Or manually:
```bash
sudo add-apt-repository ppa:graphics-drivers/ppa -y
sudo apt update
sudo apt install -y nvidia-driver-535 nvidia-dkms-535
sudo reboot
```

## Step 14: Verify GPU Works in VM

After reboot:

```bash
nvidia-smi
```

Expected output:
```
+-----------------------------------------------------------------------------------------+
| NVIDIA-SMI 535.xx.xx              Driver Version: 535.xx.xx      CUDA Version: 12.2     |
|-----------------------------------------+------------------------+----------------------+
| GPU  Name                 Persistence-M | Bus-Id          Disp.A | Volatile Uncorr. ECC |
| Fan  Temp   Perf          Pwr:Usage/Cap |           Memory-Usage | GPU-Util  Compute M. |
|                                         |                        |               MIG M. |
|=========================================+========================+======================|
|   0  NVIDIA P106-100                Off |   00000000:00:10.0 Off |                  N/A |
| 30%   35C    P0             25W /  120W |       0MiB /   6144MiB |      0%      Default |
|                                         |                        |                  N/A |
+-----------------------------------------+------------------------+----------------------+
```

## Troubleshooting

### GPU Not Visible in VM

1. **Check IOMMU groups**:
   ```bash
   for d in /sys/kernel/iommu_groups/*/devices/*; do n=${d#*/iommu_groups/*}; n=${n%%/*}; printf 'IOMMU Group %s ' "$n"; lspci -nns "${d##*/}"; done | grep NVIDIA
   ```

2. **Verify VFIO binding on host**:
   ```bash
   lspci -k | grep -A 3 -i nvidia
   ```

3. **Check VM logs**:
   ```bash
   tail -f /var/log/pve/qemu-server/<VMID>.log
   ```

### VM Fails to Start

1. **Check for conflicts**:
   - Ensure GPU is not in use by another VM
   - Verify PCI address is correct

2. **Try different machine type**:
   - Change from q35 to i440fx (or vice versa)

3. **Disable ROM-Bar**:
   - In PCI device settings, uncheck ROM-Bar

### GPU Works but Driver Fails

1. **Check secure boot**:
   ```bash
   mokutil --sb-state
   ```
   If enabled, disable in UEFI settings

2. **Verify kernel headers**:
   ```bash
   sudo apt install linux-headers-$(uname -r)
   ```

3. **Check dmesg for errors**:
   ```bash
   dmesg | grep -i nvidia
   dmesg | grep -i error
   ```

### Performance Issues

1. **Enable CPU host passthrough**:
   - Set CPU type to "host"

2. **Disable memory ballooning**:
   - Remove or disable ballooning device

3. **Use virtio drivers**:
   - Ensure using VirtIO for disk and network

4. **Pin CPU cores** (optional):
   ```bash
   nano /etc/pve/qemu-server/<VMID>.conf
   ```
   Add:
   ```
   vcpus: 3
   affinity: 0,1,2
   ```

## Advanced Configuration

### Multiple GPUs per VM

To pass multiple GPUs to a single VM:

```
hostpci0: 0000:01:00,pcie=1
hostpci1: 0000:02:00,pcie=1
hostpci2: 0000:03:00,pcie=1
```

### CPU Pinning for Better Performance

Pin specific CPU cores to VM:

```bash
nano /etc/pve/qemu-server/<VMID>.conf
```

Add:
```
vcpus: 4
affinity: 0,1,2,3
```

### Huge Pages for Memory

Enable huge pages on Proxmox host:

```bash
nano /etc/sysctl.conf
```

Add:
```
vm.nr_hugepages = 4096
```

Apply:
```bash
sysctl -p
```

Update VM config:
```
hugepages: 1024
```

### PCIe ACS Override Patch

If GPUs share IOMMU groups, use ACS override patch:

```bash
nano /etc/default/grub
```

Ensure this is in kernel parameters:
```
pcie_acs_override=downstream,multifunction
```

## VM Template Creation

Once you have a working VM, create a template:

1. Clean up the VM:
   ```bash
   sudo apt clean
   sudo apt autoremove
   sudo rm -rf /tmp/*
   sudo rm -rf ~/.bash_history
   ```

2. Shutdown VM

3. In Proxmox, right-click VM > "Convert to template"

4. Clone template for new VMs:
   - Right-click template > "Clone"
   - Choose "Full Clone"
   - Assign new GPU in hardware settings

## Resource Allocation Strategy

For 5 GPUs and 96GB RAM:

### Option 1: Maximum VMs (5 VMs)
- VM1: 3 vCPUs, 16GB RAM, GPU 1
- VM2: 3 vCPUs, 16GB RAM, GPU 2
- VM3: 3 vCPUs, 16GB RAM, GPU 3
- VM4: 3 vCPUs, 16GB RAM, GPU 4
- VM5: 3 vCPUs, 16GB RAM, GPU 5
- Reserve: 6 vCPUs, 16GB RAM for host

### Option 2: Balanced (3 VMs)
- VM1: 6 vCPUs, 24GB RAM, GPU 1
- VM2: 6 vCPUs, 24GB RAM, GPU 2
- VM3: 6 vCPUs, 24GB RAM, GPU 3
- Reserve: 2 GPUs for future expansion

### Option 3: High Performance (2 VMs)
- VM1: 10 vCPUs, 40GB RAM, GPU 1+2+3
- VM2: 10 vCPUs, 40GB RAM, GPU 4+5
- Maximum power per VM for large models

## Backup and Migration

### Backup VM with GPU Passthrough

1. **Snapshot before backup**:
   - Remove GPU temporarily for backup
   - Create backup
   - Re-add GPU

2. **Backup configuration**:
   ```bash
   cp /etc/pve/qemu-server/<VMID>.conf /root/vm-backup/
   ```

### Migrate VM to Another Host

1. **Export VM**:
   ```bash
   vzdump <VMID> --dumpdir /var/lib/vz/dump
   ```

2. **Copy to new host**:
   ```bash
   scp /var/lib/vz/dump/vzdump-qemu-<VMID>-*.vma.zst new-host:/var/lib/vz/dump/
   ```

3. **Restore on new host**:
   ```bash
   qmrestore vzdump-qemu-<VMID>-*.vma.zst <NEW-VMID>
   ```

4. **Update GPU PCI address** for new host hardware

## Best Practices

1. **Always update Proxmox before major changes**
2. **Test with one GPU before configuring all five**
3. **Keep host system minimal (no unnecessary services)**
4. **Use dedicated network bridge for AI traffic if high throughput needed**
5. **Monitor temperatures and power usage**
6. **Document PCI addresses for each GPU**
7. **Create templates after successful configuration**
8. **Regular backups of VM configurations**

## References

- Proxmox PCI Passthrough: https://pve.proxmox.com/wiki/PCI_Passthrough
- VFIO GPU Passthrough: https://wiki.archlinux.org/title/PCI_passthrough_via_OVMF
- NVIDIA Documentation: https://docs.nvidia.com/datacenter/tesla/index.html
