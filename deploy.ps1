# Deployment automation script
param(
    [string]$Version = "7.1.0",
    [string]$Environment = "local",  # local, staging, production
    [string]$RegistryImage = ""  # Optional: use image from registry
)

$ErrorActionPreference = "Stop"

Write-Host "Deploying DreamFactory $Version" -ForegroundColor Green
Write-Host "Environment: $Environment" -ForegroundColor Cyan

# Update docker-compose.yml with version
if (-not [string]::IsNullOrEmpty($RegistryImage)) {
    Write-Host "Using registry image: $RegistryImage" -ForegroundColor Yellow
    (Get-Content docker-compose.yml) -replace 'image: dreamfactory/df-docker:.*', "image: $RegistryImage" | Set-Content docker-compose.yml
} else {
    (Get-Content docker-compose.yml) -replace 'image: dreamfactory/df-docker:.*', "image: dreamfactory/df-docker:$Version" | Set-Content docker-compose.yml
}

# Stop existing containers
Write-Host "Stopping existing containers..." -ForegroundColor Cyan
docker compose down

# Pull latest images
Write-Host "Pulling latest images..." -ForegroundColor Cyan
docker compose pull

# Start services
Write-Host "Starting services..." -ForegroundColor Green
docker compose up -d

# Wait for health checks
Write-Host "Waiting for services to be healthy..." -ForegroundColor Cyan
Start-Sleep -Seconds 10

# Show status
Write-Host ""
Write-Host "Deployment Status:" -ForegroundColor Green
docker compose ps

Write-Host ""
Write-Host "Access DreamFactory at: http://localhost" -ForegroundColor Yellow