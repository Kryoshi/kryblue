
#!/usr/bin/env bash
set -euo pipefail

# Copy files included by the current Universal Blue template
cp -a /ctx/system_files/. /

# ============================================================
# Repositories
# ============================================================

# Docker CE
curl -fsSL --retry 3 \
  https://download.docker.com/linux/fedora/docker-ce.repo \
  -o /etc/yum.repos.d/docker-ce.repo

rpm --import https://download.docker.com/linux/fedora/gpg

# Visual Studio Code
rpm --import https://packages.microsoft.com/keys/microsoft.asc

cat > /etc/yum.repos.d/vscode.repo <<'REPO'
[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
autorefresh=1
type=rpm-md
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
REPO

# ============================================================
# Packages
# ============================================================

packages=(
  # Development
  git
  gh
  just
  code

  # Docker Engine + Dev Containers
  docker-ce
  docker-ce-cli
  containerd.io
  docker-buildx-plugin
  docker-compose-plugin

  # Gaming
  steam
  steam-devices
  gamescope
  gamemode
  mangohud
  protontricks
  vkBasalt

  # GNOME Extensions
  gnome-shell-extension-appindicator
  gnome-shell-extension-blur-my-shell
  gnome-shell-extension-caffeine
  gnome-shell-extension-frippery-move-clock
  gnome-shell-extension-vertical-workspaces
  
  # Hardware monitoring and system info
  vulkan-tools
  glx-utils
  lm_sensors
  fastfetch

  # Networking
  tailscale
)

dnf5 install -y "${packages[@]}"

# ============================================================
# libunrar — STALKER GAMMA archive extraction
# ============================================================

# Ensure RPM Fusion signing keys are available
dnf5 install -y distribution-gpg-keys

# Configure RPM Fusion Nonfree, restricted to libunrar
cat > /etc/yum.repos.d/libunrar.repo <<'REPO'
[libunrar]
name=RPM Fusion Nonfree $releasever - libunrar
metalink=https://mirrors.rpmfusion.org/metalink?repo=nonfree-fedora-$releasever&arch=$basearch
enabled=0
gpgcheck=1
gpgkey=file:///usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-nonfree-fedora-$releasever
includepkgs=libunrar

[libunrar-updates]
name=RPM Fusion Nonfree $releasever - libunrar Updates
metalink=https://mirrors.rpmfusion.org/metalink?repo=nonfree-fedora-updates-released-$releasever&arch=$basearch
enabled=0
gpgcheck=1
gpgkey=file:///usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-nonfree-fedora-$releasever
includepkgs=libunrar
REPO

# Install libunrar with package signature verification
dnf5 install -y --enablerepo=libunrar,libunrar-updates \
  libunrar

# Remove RPM Fusion repositories from the final image
rm -f /etc/yum.repos.d/libunrar.repo

# ============================================================
# Shatter Shell (Pop Shell replacement)
# ============================================================

# Configure the official Terra repository with GPG verification
cat > /etc/yum.repos.d/terra.repo <<'REPO'
[terra]
name=Terra $releasever
baseurl=https://repos.fyralabs.com/terra$releasever
enabled=0
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://repos.fyralabs.com/terra$releasever/key.asc
REPO

# Install Shatter Shell with package and repository signature checks
dnf5 install -y --enablerepo=terra \
  gnome-shell-extension-shatter-shell

# Remove Terra repository from the final image
rm -f /etc/yum.repos.d/terra.repo

# ============================================================
# Nerd Font — JetBrains Mono
# ============================================================

NERD_FONT_VERSION="v3.5.1"
NERD_FONT_DIR="/usr/share/fonts/JetBrainsMonoNerdFont"

mkdir -p "$NERD_FONT_DIR"

curl -fsSL --retry 3 \
  "https://github.com/ryanoasis/nerd-fonts/releases/download/${NERD_FONT_VERSION}/JetBrainsMono.tar.xz" \
  -o /tmp/JetBrainsMono.tar.xz

tar -xJf /tmp/JetBrainsMono.tar.xz \
  -C "$NERD_FONT_DIR"

rm -f /tmp/JetBrainsMono.tar.xz

fc-cache -f "$NERD_FONT_DIR"

# ============================================================
# Starship
# ============================================================

# Install from the Fedora COPR, then remove
dnf5 -y copr enable atim/starship
dnf5 install -y starship
dnf5 -y copr remove atim/starship

# ============================================================
# CoolerControl
# ============================================================

# Install from the official CoolerControl COPR, then remove
dnf5 -y copr enable codifryed/CoolerControl
dnf5 install -y coolercontrold coolercontrol
dnf5 -y copr remove codifryed/CoolerControl

# # ============================================================
# # Sunshine - Moonlight game streaming host
# # ============================================================

# # Install from official LizardByte stable COPR, then remove
# dnf5 -y copr enable lizardbyte/stable
# dnf5 install -y Sunshine
# dnf5 -y copr remove lizardbyte/stable

# ============================================================
# Punktfunk — Game streaming host
# ============================================================

# Install from the official signed Fedora 45 repository, then remove
cat > /etc/yum.repos.d/punktfunk.repo <<'REPO'
[punktfunk]
name=Punktfunk
baseurl=https://git.unom.io/api/packages/unom/rpm/fedora-45
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://git.unom.io/api/packages/unom/rpm/repository.key
       https://git.unom.io/api/packages/unom/generic/punktfunk-keys/1/RPM-GPG-KEY-punktfunk
REPO

dnf5 install -y \
  punktfunk \
  punktfunk-web \
  punktfunk-scripting \
  punktfunk-gamescope

# Remove Punktfunk repository from the final image
rm -f /etc/yum.repos.d/punktfunk.repo

# ============================================================
# Remove unwanted base applications
# ============================================================

unwanted_packages=(
  firefox
  firefox-langpacks
  gnome-tour
  gnome-contacts
  malcontent-control
  yelp
  gnome-characters
)

# Only remove packages that are actually installed
installed_packages=()

for package in "${unwanted_packages[@]}"; do
  if rpm -q "$package" &>/dev/null; then
    installed_packages+=("$package")
  fi
done

if ((${#installed_packages[@]})); then
  dnf5 remove -y "${installed_packages[@]}"
fi

# ============================================================
# Services
# ============================================================

systemctl enable docker.service
systemctl enable coolercontrold.service
systemctl enable tailscaled.service
