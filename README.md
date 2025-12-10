# MyArchInstaller

Minimal Arch Linux installer for UEFI systems.

⚠️ **WARNING**
- The script will COMPLETELY wipe the target disk.
- Default disk: `/dev/nvme0n1`
- UEFI only.

## Requirements
- Arch Linux ISO
- Internet connection
- UEFI system

## Usage (from Arch ISO)

```bash
# connect to internet
ping archlinux.org

# download script
curl -LO https://raw.githubusercontent.com/YOUR_USERNAME/MyArchInstaller/main/install_arch.sh

# make executable
chmod +x install_arch.sh

# run installer
./install_arch.sh
