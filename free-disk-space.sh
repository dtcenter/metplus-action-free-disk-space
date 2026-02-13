#!/bin/bash

# GitHub Action to free up disk space on GitHub Actions runners
# Based on: https://github.com/actions/virtual-environments/issues/2840

set -euo pipefail

# Function to detect if we're running on a self-hosted runner
is_self_hosted_runner() {
    local self_hosted_indicators=0
    
    echo "Checking runner environment..."
    
    # Method 1: Check for GitHub-hosted runner environment variables
    if [ -z "${RUNNER_ENVIRONMENT:-}" ]; then
        echo "❌ RUNNER_ENVIRONMENT not set (expected on GitHub-hosted runners)"
        ((self_hosted_indicators++))
    elif [ "${RUNNER_ENVIRONMENT}" != "github-hosted" ]; then
        echo "❌ RUNNER_ENVIRONMENT is '${RUNNER_ENVIRONMENT}' (not 'github-hosted')"
        ((self_hosted_indicators++))
    else
        echo "✅ RUNNER_ENVIRONMENT is 'github-hosted'"
    fi
    
    # Method 2: Check for ImageOS environment variable (present on GitHub-hosted)
    if [ -z "${ImageOS:-}" ]; then
        echo "❌ ImageOS environment variable not found (expected on GitHub-hosted runners)"
        ((self_hosted_indicators++))
    else
        echo "✅ ImageOS found: ${ImageOS}"
    fi
    
    # Method 3: Check for typical GitHub-hosted runner directories
    if [ ! -d "/opt/hostedtoolcache" ]; then
        echo "❌ /opt/hostedtoolcache directory not found (expected on GitHub-hosted runners)"
        ((self_hosted_indicators++))
    else
        echo "✅ /opt/hostedtoolcache directory found"
    fi
    
    # Method 4: Check hostname pattern (GitHub-hosted runners have specific patterns)
    hostname=$(hostname)
    if [[ ! "$hostname" =~ ^(fv-az|fv-az[0-9]|GitHub-Actions-|runner) ]]; then
        echo "❌ Hostname '$hostname' doesn't match GitHub-hosted runner pattern"
        ((self_hosted_indicators++))
    else
        echo "✅ Hostname '$hostname' matches GitHub-hosted runner pattern"
    fi
    
    # Method 5: Check for runner user (GitHub-hosted runners typically use 'runner' user)
    current_user=$(whoami)
    if [ "$current_user" != "runner" ]; then
        echo "❌ Current user is '$current_user' (expected 'runner' on GitHub-hosted)"
        ((self_hosted_indicators++))
    else
        echo "✅ Current user is 'runner'"
    fi
    
    # Method 6: Check for Azure VM metadata (GitHub-hosted runners run on Azure)
    if command -v curl >/dev/null 2>&1; then
        if curl -s -f -m 5 -H "Metadata: true" "http://169.254.169.254/metadata/instance/compute/vmId?api-version=2021-02-01" >/dev/null 2>&1; then
            echo "✅ Azure VM metadata accessible (suggests GitHub-hosted runner)"
        else
            echo "❌ Azure VM metadata not accessible"
            ((self_hosted_indicators++))
        fi
    fi
    
    # If we have 3 or more indicators suggesting self-hosted, consider it self-hosted
    if [ $self_hosted_indicators -ge 3 ]; then
        return 0  # Self-hosted detected
    fi

    return 1  # Appears to be GitHub-hosted
}

echo "=============================================================================="
echo "Free Disk Space Action - Safety Check"
echo "=============================================================================="

# Detect runner type
if is_self_hosted_runner; then
    echo ""
    echo "🚨 WARNING: This appears to be a SELF-HOSTED RUNNER!"
    echo ""
    echo "This action removes system files and packages, which can damage"
    echo "self-hosted runner machines. It should only be used on ephemeral"
    echo "GitHub-hosted runners."
    echo ""
    exit 1
else
    echo "✅ This appears to be a GitHub-hosted runner. Proceeding with cleanup..."
    echo ""
fi

echo "=============================================================================="
echo "Freeing up disk space on CI system"
echo "=============================================================================="

echo "Available storage before cleanup:"
df -h

# Function to remove directory if it exists
remove_directory() {
    local dir="$1"
    if [ -d "$dir" ]; then
        echo "Removing directory: $dir"
        sudo rm -rf "$dir"
    else
        echo "Directory does not exist: $dir"
    fi
}

# Function to remove package patterns
remove_packages() {
    local pattern="$1"
    echo "Removing packages matching pattern: $pattern"
    if dpkg-query -W -f='${Package}\n' | grep -q "$pattern"; then
        sudo apt-get remove -y "$pattern" || echo "Failed to remove some packages matching $pattern"
    else
        echo "No packages found matching pattern: $pattern"
    fi
}

echo "Listing 100 largest packages:"
dpkg-query -Wf '${Installed-Size}\t${Package}\n' | sort -n | tail -n 100

# Remove .NET if requested
if [ "${REMOVE_DOTNET:-true}" = "true" ]; then
    echo "Removing .NET..."
    remove_directory "/usr/share/dotnet"
    remove_directory "/usr/local/share/dotnet"
    remove_packages "'^dotnet-.*'"
fi

# Remove Android if requested  
if [ "${REMOVE_ANDROID:-true}" = "true" ]; then
    echo "Removing Android SDK..."
    remove_directory "/usr/local/lib/android"
    remove_directory "${ANDROID_SDK_ROOT:-/usr/local/lib/android}"
    remove_directory "${ANDROID_HOME:-/usr/local/lib/android}"
fi

# Remove Haskell if requested
if [ "${REMOVE_HASKELL:-true}" = "true" ]; then
    echo "Removing Haskell..."
    remove_directory "/opt/ghc"
    remove_directory "/usr/local/.ghcup"
fi

# Remove CodeQL if requested
if [ "${REMOVE_CODEQL:-false}" = "true" ]; then
    echo "Removing CodeQL..."
    remove_directory "/opt/hostedtoolcache/CodeQL"
fi

# Remove tool cache if requested
if [ "${TOOL_CACHE:-true}" = "true" ]; then
    echo "Removing tool cache..."
    remove_directory "${AGENT_TOOLSDIRECTORY:-/opt/hostedtoolcache}"
fi

# Remove swap storage if requested
if [ "${SWAP_STORAGE:-false}" = "true" ]; then
    echo "Removing swap storage..."
    sudo swapoff -a
    sudo rm -f /mnt/swapfile
fi

# Remove large directories
echo "Removing other large directories..."
remove_directory "/usr/local/share/boost"
remove_directory "/usr/local/graalvm"
remove_directory "/usr/local/share/powershell"
remove_directory "/usr/local/share/chromium"
remove_directory "/usr/local/lib/node_modules"

# Remove large packages
echo "Removing large packages..."
remove_packages "'^llvm-.*'"
remove_packages "'php.*'"
remove_packages "'^mongodb-.*'"
remove_packages "'^mysql-.*'"

echo "Removing specific large packages..."
sudo apt-get remove -y \
    azure-cli \
    google-cloud-sdk \
    hhvm \
    google-chrome-stable \
    firefox \
    powershell \
    mono-devel \
    libgl1-mesa-dri \
    || echo "Some packages were not found or could not be removed"

sudo apt-get autoremove -y
sudo apt-get clean

echo "Available storage after package cleanup:"
df -h

# Remove Docker images if requested
if [ "${REMOVE_DOCKER_IMAGES:-true}" = "true" ]; then
    echo "=============================================================================="
    echo "Cleaning up Docker"
    echo "=============================================================================="
    
    echo "Docker images before cleanup:"
    docker images || echo "Docker not available or no images found"
    
    echo "Removing Docker images..."
    docker image prune -af || echo "Docker cleanup failed"

    echo "Removing Docker build cache..."
    docker builder prune -af

    echo "Performing full Docker system prune..."
    docker system prune -af

    echo "Docker images after cleanup:"
    docker images || echo "Docker not available"
fi

echo "=============================================================================="
echo "Cleanup completed"
echo "=============================================================================="

echo "Available storage after cleanup:"
df -h

# Calculate space freed
echo "Disk space summary:"
df -h / | tail -1 | awk '{print "Available space: " $4 " (Used: " $5 ")"}'
