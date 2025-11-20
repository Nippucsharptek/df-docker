# DreamFactory Docker Build & Deployment Guide

This repository produces a hardened DreamFactory image based on a customizable `df-base-img` layer.  
By default we supply a local base (`df-base-img:v7-slim`) built from `Dockerfile.base`, which installs only the
runtime components DreamFactory needs (NGINX, PHP 8.3 + extensions, cron, composer).  
If you still use the upstream `dreamfactorysoftware/df-base-img`, expect ~2.3 GB total size because it bundles many
database drivers and build toolchains. Building the slim base yourself typically trims several hundred MB.

The goal is to build a **versioned, reproducible image**, scan it for vulnerabilities, push it to Docker Hub or Azure
Container Registry (ACR), and deploy it with Docker Compose using the published tag (never `latest`).

---

## 1. Prerequisites

- Docker 24.x or later (Docker Desktop or Engine)
- Docker Compose V2
- Git (for build metadata)
- Optional:  
  - [Trivy](https://github.com/aquasecurity/trivy) for vulnerability scanning  
  - Azure CLI (`az`) for pushing to ACR  
  - Docker Hub account for publishing public images

---

## 2. (Optional) Building the base image

If you control your own registry or simply want a smaller runtime, build the base image first:

```powershell
# Windows PowerShell / PowerShell 7
docker build -f Dockerfile.base -t df-base-img:v7-slim .

# Push to a registry (optional)
docker tag df-base-img:v7-slim myacr.azurecr.io/df-base-img:v7-slim
docker push myacr.azurecr.io/df-base-img:v7-slim
```

Then point the main build to it:
- Set `BASE_IMAGE_REPO` (e.g., `myacr.azurecr.io/df-base-img`)
- Set `BASE_IMAGE_VERSION` (e.g., `v7-slim`)

You can keep using the upstream `dreamfactorysoftware/df-base-img:v7` by overriding these build args, but the new base
provides a lighter starting point.

---

## 3. Building Images

### PowerShell (Windows & cross-platform PowerShell 7)
```powershell
# Build semantic version 7.1.0 with Git SHA suffix
.\build.ps1 -DreamFactoryVersion "7.1.0"

# Build and push to Docker Hub
.\build.ps1 -DreamFactoryVersion "7.1.0" -Push -RegistryType dockerhub -Registry "mydockerhubuser"

# Build and push to Azure Container Registry
.\build.ps1 -DreamFactoryVersion "7.1.0" -Push -RegistryType acr -Registry "myACRName"
```

### Bash (Linux / macOS / WSL)
```bash
chmod +x build.sh
./build.sh DREAMFACTORY_VERSION=7.1.0 IMAGE_NAME=myrepo/df-docker

# Build for ACR
REGISTRY=myacr.azurecr.io IMAGE_NAME=dreamfactory/df-docker ./build.sh DREAMFACTORY_VERSION=7.1.0
```

Both scripts produce **three tags** (no `latest`):
1. `dreamfactory/df-docker:<version>-<gitsha>`
2. `dreamfactory/df-docker:<version>`
3. `dreamfactory/df-docker:v<version>`

---

## 4. Vulnerability Scanning

Always scan **before pushing**.

### Trivy (default)
```powershell
.\scan-security.ps1 -ImageName "dreamfactory/df-docker:7.1.0" -Scanner trivy
```

### Docker Scout (built into Docker Desktop/CLI)
```powershell
.\scan-security.ps1 -ImageName "dreamfactory/df-docker:7.1.0" -Scanner docker-scout
```

Investigate HIGH/CRITICAL findings and rebuild the base image only if necessary (most CVEs belong to the upstream base).

---

## 5. Publishing Images

### Docker Hub
```powershell
.\push-image.ps1 -ImageTag "dreamfactory/df-docker:7.1.0" -RegistryType dockerhub -DockerHubUsername "mydockerhubuser"
```

### Azure Container Registry
```powershell
.\push-image.ps1 -ImageTag "dreamfactory/df-docker:7.1.0" -RegistryType acr -RegistryName "myACRName"
```

These scripts log in, retag, and push all generated tags.  
You can also run `docker push` manually using the same tags.

---

## 6. Deploying with Docker Compose

1. Create an `.env` file (see `.env.example`) with your database credentials and the published image:
   ```dotenv
   DF_IMAGE=myacr.azurecr.io/dreamfactory/df-docker:7.1.0
   MYSQL_ROOT_PASSWORD=supersecret
   MYSQL_PASSWORD=supersecret
   HTTP_PORT=8080
   ```
2. Bring the stack up:
   ```powershell
   docker compose up -d
   ```

`docker-compose.yml` reads `DF_IMAGE` so every environment can pin to a specific tag pulled from your registry.  
The file also declares health checks for MySQL, Redis, and the DreamFactory web container.

To redeploy a new version:
```powershell
.\deploy.ps1 -Version "7.1.1"              # local image
.\deploy.ps1 -RegistryImage $env:DF_IMAGE  # explicit registry tag
```

---

## 7. Recommended Workflow Checklist

1. `git pull`
2. `./build.sh DREAMFACTORY_VERSION=7.1.0` (or `.\\build.ps1`)
3. `.\scan-security.ps1 -ImageName dreamfactory/df-docker:7.1.0`
4. `.\push-image.ps1 -ImageTag dreamfactory/df-docker:7.1.0 -RegistryType acr -RegistryName myACR`
5. `docker compose pull && docker compose up -d` (or `.\deploy.ps1`)

Document the scan results (Trivy JSON output) if your process requires audit trails.

---

## 8. Additional Hardening Ideas

- **Base image slimming:** If you control `dreamfactorysoftware/df-base-img`, consider removing unused database drivers,
  Node/NPM tooling, and optional PHP extensions to bring the total image size below 2 GB.
- **Signed releases:** Pin the `BRANCH` argument to a specific tag or commit hash to guarantee determinism.
- **Non-root runtime:** PHP-FPM and NGINX already run as `www-data`, but you can switch the final `USER` to `www-data`
  if you confirm the entrypoint supports it.
- **CI integration:** Wire `build.ps1`, `scan-security.ps1`, and `push-image.ps1` into your CI pipeline so every merge
  produces a scanned artifact uploaded to your registry automatically.

---

With these steps you now meet the optimization requirements: reproducible versioned builds, documented security scanning,
registry publishing, and deployment automation without relying on floating `latest` tags.
# Building DreamFactory Docker Image

## Quick Start

### Using Docker Compose (Recommended for local development)
```bash
docker compose build
docker compose up -d
```

### Using Build Scripts

#### Linux/Mac (bash)
```bash
chmod +x build.sh
./build.sh
```

#### Windows (PowerShell)
```powershell
.\build.ps1
```

#### Custom Build Parameters
```bash
# Linux/Mac
./build.sh --branch=master --version=7.1.0

# Windows PowerShell
.\build.ps1 -Branch "master" -DreamFactoryVersion "7.1.0" -ImageName "myregistry/dreamfactory"
```

## Manual Build with Versioning

```bash
docker build \
  --build-arg DREAMFACTORY_VERSION=7.x \
  --build-arg BRANCH=master \
  --build-arg BASE_IMAGE_VERSION=v7 \
  --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
  --build-arg VCS_REF=$(git rev-parse --short HEAD) \
  --build-arg VERSION=7.x-$(git rev-parse --short HEAD) \
  -t dreamfactory/df-docker:latest \
  -t dreamfactory/df-docker:7.x \
  -t dreamfactory/df-docker:7.x-$(git rev-parse --short HEAD) \
  .
```

## Running Locally

After building, run the image:

```bash
# Basic run
docker run -d -p 80:80 dreamfactory/df-docker:latest

# With environment variables
docker run -d -p 80:80 \
  -e SERVERNAME=localhost \
  -e DB_DRIVER=mysql \
  -e DB_HOST=mysql \
  -e DB_USERNAME=df_admin \
  -e DB_PASSWORD=df_admin \
  -e DB_DATABASE=dreamfactory \
  dreamfactory/df-docker:latest
```

## Image Tags and Versioning

The optimized Dockerfile includes:
- **Version labels**: OCI-compliant labels for version tracking
- **Build metadata**: Build date, VCS reference, and version information
- **Multiple tags**: Version-specific, branch-specific, and latest tags

### Tag Strategy
- `latest`: Most recent build
- `7.x`: Major version tag
- `7.x-<commit-hash>`: Specific build with commit reference

## Security Features

1. **.dockerignore**: Prevents sensitive files from being included
2. **Minimal base image**: Uses specific version tags
3. **Reduced attack surface**: Removes .git directory and unnecessary packages
4. **Healthcheck**: Monitors container health
5. **Non-root operations**: Minimizes privilege escalation where possible

## Pushing to Registry

### Docker Hub
```bash
docker tag dreamfactory/df-docker:latest yourusername/dreamfactory:latest
docker push yourusername/dreamfactory:latest
```

### Azure Container Registry (ACR)
```bash
# Login to ACR
az acr login --name <your-acr-name>

# Tag for ACR
docker tag dreamfactory/df-docker:latest <your-acr-name>.azurecr.io/dreamfactory:latest

# Push to ACR
docker push <your-acr-name>.azurecr.io/dreamfactory:latest
```

## Build Arguments

| Argument | Default | Description |
|----------|---------|-------------|
| `DREAMFACTORY_VERSION` | `7.x` | DreamFactory version |
| `BRANCH` | `master` | Git branch to clone |
| `BASE_IMAGE_VERSION` | `v7` | Base image version tag |
| `BUILD_DATE` | Current date | Build timestamp |
| `VCS_REF` | Git commit hash | Source control reference |
| `VERSION` | Auto-generated | Full version tag |

## Optimization Features

1. **Layer caching**: Optimized RUN commands for better cache utilization
2. **Reduced image size**: Removes unnecessary files and caches
3. **Single-layer operations**: Combined related operations
4. **Shallow git clone**: Uses `--depth 1` to reduce size
5. **Cleanup**: Removes temporary files and package caches


