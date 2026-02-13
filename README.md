# METplus Free Disk Space Action

This GitHub Action frees up disk space on GitHub Actions runners by removing unused tools and packages.
It's particularly useful for workflows that need extra disk space for building large applications or processing large datasets.

## Version History

### v2

- Adds additional Docker pruning
- Fixes detection of self-hosted runners to match new hostname pattern for GitHub-hosted runners

### v1

- Initial release

## Features

- Removes .NET tools and packages
- Removes Android SDK
- Removes Haskell (GHC) 
- Removes large packages (LLVM, PHP, MongoDB, MySQL, etc.)
- Removes tool cache directory
- Cleans up Docker images
- Configurable options for selective cleanup
- Shows disk usage before and after cleanup

## Usage

### Basic Usage

```yaml
steps:
  - name: Free Disk Space
    uses: dtcenter/metplus-action-free-disk-space@v1
```

### Advanced Usage with Custom Options

```yaml
steps:
  - name: Free Disk Space
    uses: dtcenter/metplus-action-free-disk-space@v1
    with:
      remove-dotnet: 'true'
      remove-android: 'true' 
      remove-haskell: 'true'
      remove-codeql: 'false'
      remove-docker-images: 'true'
      tool-cache: 'true'
      swap-storage: 'false'
```


## Inputs

| Input | Description | Required | Default |
|-------|-------------|----------|---------|
| `remove-dotnet` | Remove .NET tools and packages | No | `true` |
| `remove-android` | Remove Android SDK | No | `true` |
| `remove-haskell` | Remove Haskell (GHC) | No | `true` |
| `remove-codeql` | Remove CodeQL databases | No | `false` |
| `remove-docker-images` | Remove Docker images | No | `true` |
| `tool-cache` | Remove tool cache ($AGENT_TOOLSDIRECTORY) | No | `true` |
| `swap-storage` | Remove swap storage | No | `false` |

## Self-Hosted Runner Safety

🚨 **This action automatically detects self-hosted runners and will refuse to run.**

This action removes system files and packages that could damage self-hosted runner machines. It's designed for ephemeral GitHub-hosted runners only.


## Space Freed

This action typically frees up **25-30 GB** of disk space on standard GitHub Actions runners, bringing available space from ~14GB to ~40GB.

## Compatibility

- ✅ Ubuntu runners (ubuntu-latest, ubuntu-20.04, ubuntu-22.04)
- ❌ Windows runners (not supported)
- ❌ macOS runners (not supported)

## What Gets Removed

### Always Removed (unless disabled)
- .NET SDK and runtime (`/usr/share/dotnet`, `/usr/local/share/dotnet`)
- Android SDK (`/usr/local/lib/android`, `$ANDROID_HOME`, `$ANDROID_SDK_ROOT`)
- Haskell GHC (`/opt/ghc`, `/usr/local/.ghcup`)
- Tool cache (`$AGENT_TOOLSDIRECTORY`, `/opt/hostedtoolcache`)
- Large packages: LLVM, PHP, MongoDB, MySQL
- Specific tools: Azure CLI, Google Cloud SDK, Chrome, Firefox, PowerShell
- Docker images (pruned)

### Optional Removals
- CodeQL databases (`/opt/hostedtoolcache/CodeQL`)
- Swap storage (`/mnt/swapfile`)

### Other Cleanup
- Package cache cleanup (`apt-get clean`, `apt-get autoremove`)
- Large directories: Boost, GraalVM, PowerShell, Chromium, Node modules

## Safety Notes

- ⚠️ This action removes system packages and tools **permanently**
- ✅ Only use on **ephemeral runners** (GitHub Actions runners are perfect for this)
- ⚠️ Some removals may affect other tools in your workflow
- ✅ **Automatically detects and blocks self-hosted runners**
- ✅ Test thoroughly before using in production workflows

## Detection Methods for Self-Hosted Runners

The action uses multiple methods to detect self-hosted runners:

1. `RUNNER_ENVIRONMENT` environment variable
2. `ImageOS` environment variable  
3. `/opt/hostedtoolcache` directory presence
4. Hostname patterns (GitHub-hosted runners have specific patterns)
5. Current user (GitHub-hosted runners use `runner` user)
6. Azure VM metadata accessibility

## License

Apache License 2.0

## Contributing

Issues and pull requests are welcome! Please ensure any changes maintain the safety protections for self-hosted runners.
