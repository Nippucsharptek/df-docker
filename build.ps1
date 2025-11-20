# PowerShell build script for DreamFactory Docker image with versioning
param(
    [string]$DreamFactoryVersion = "7.1.0",
    [string]$Branch = "master",
    [string]$BaseImageRepo = "df-base-img",
    [string]$BaseImageVersion = "v7-slim",
    [string]$ImageName = "dreamfactory/df-docker",
    [string]$Registry = "",
    [string]$VersionTag = "",
    [switch]$Push = $false,
    [string]$RegistryType = "dockerhub"  # "dockerhub" or "acr"
)

$ErrorActionPreference = "Stop"

# Get build metadata
$BuildDate = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
$VcsRef = "unknown"
try {
    $VcsRef = (git rev-parse --short HEAD 2>$null)
    if (-not $VcsRef) { $VcsRef = "unknown" }
} catch {
    $VcsRef = "unknown"
}

# Determine version tag
if ([string]::IsNullOrEmpty($VersionTag)) {
    if ($VcsRef -ne "unknown") {
        $VersionTag = "${DreamFactoryVersion}-${VcsRef}"
    } else {
        $VersionTag = "${DreamFactoryVersion}-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    }
}

# Build arguments
$BuildArgs = @(
    "--build-arg", "DREAMFACTORY_VERSION=${DreamFactoryVersion}",
    "--build-arg", "BRANCH=${Branch}",
    "--build-arg", "BASE_IMAGE_REPO=${BaseImageRepo}",
    "--build-arg", "BASE_IMAGE_VERSION=${BaseImageVersion}",
    "--build-arg", "BUILD_DATE=${BuildDate}",
    "--build-arg", "VCS_REF=${VcsRef}",
    "--build-arg", "VERSION=${VersionTag}"
)

# Image tags
$Tags = @()
if (-not [string]::IsNullOrEmpty($Registry)) {
    $FullImageName = "${Registry}/${ImageName}"
} else {
    $FullImageName = $ImageName
}

# Add tags - NO "latest" tag, use version tags only
$Tags += "${FullImageName}:${VersionTag}"
$Tags += "${FullImageName}:${DreamFactoryVersion}"
$Tags += "${FullImageName}:v${DreamFactoryVersion}"

# Build the image
Write-Host "Building DreamFactory Docker image..." -ForegroundColor Green
Write-Host "Version: ${VersionTag}" -ForegroundColor Cyan
Write-Host "Branch: ${Branch}" -ForegroundColor Cyan
Write-Host "Build Date: ${BuildDate}" -ForegroundColor Cyan
Write-Host "VCS Ref: ${VcsRef}" -ForegroundColor Cyan
Write-Host ""

# Build with all tags
$TagArgs = @()
foreach ($tag in $Tags) {
    $TagArgs += "-t"
    $TagArgs += $tag
}

$allArgs = $BuildArgs + $TagArgs + "."
docker build @allArgs

if ($LASTEXITCODE -ne 0) {
    Write-Host "Build failed!" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "Build completed successfully!" -ForegroundColor Green
Write-Host ""
Write-Host "Image tags:" -ForegroundColor Yellow
foreach ($tag in $Tags) {
    Write-Host "  - ${tag}" -ForegroundColor White
}

# Push to registry if requested
if ($Push) {
    Write-Host ""
    Write-Host "Pushing images to registry..." -ForegroundColor Green
    
    if ($RegistryType -eq "acr") {
        # Login to ACR
        Write-Host "Logging in to Azure Container Registry..." -ForegroundColor Cyan
        az acr login --name $Registry
    }
    
    foreach ($tag in $Tags) {
        Write-Host "Pushing ${tag}..." -ForegroundColor Cyan
        docker push $tag
        if ($LASTEXITCODE -ne 0) {
            Write-Host "Failed to push ${tag}" -ForegroundColor Red
            exit 1
        }
    }
    
    Write-Host ""
    Write-Host "All images pushed successfully!" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "To push to registry, run with -Push parameter:" -ForegroundColor Yellow
    Write-Host "  .\build.ps1 -Push -RegistryType dockerhub" -ForegroundColor White
    Write-Host "  .\build.ps1 -Push -RegistryType acr -Registry your-acr-name" -ForegroundColor White
}

Write-Host ""
Write-Host "To run locally:" -ForegroundColor Yellow
Write-Host "  docker run -d -p 80:80 $($Tags[0])" -ForegroundColor White