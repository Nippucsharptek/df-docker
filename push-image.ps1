# Push Docker image to registry
param(
    [Parameter(Mandatory=$true)]
    [string]$ImageTag,  # e.g., "dreamfactory/df-docker:7.1.0"
    
    [Parameter(Mandatory=$true)]
    [ValidateSet("dockerhub", "acr")]
    [string]$RegistryType,
    
    [string]$RegistryName = "",  # For ACR: your-acr-name
    [string]$DockerHubUsername = "",  # For Docker Hub
    [string]$NewTag = ""  # Optional: tag with different name
)

$ErrorActionPreference = "Stop"

Write-Host "Pushing image: $ImageTag" -ForegroundColor Green
Write-Host "Registry Type: $RegistryType" -ForegroundColor Cyan

if ($RegistryType -eq "acr") {
    if ([string]::IsNullOrEmpty($RegistryName)) {
        Write-Host "Error: RegistryName is required for ACR" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "Logging in to Azure Container Registry: $RegistryName" -ForegroundColor Cyan
    az acr login --name $RegistryName
    
    $acrImage = "${RegistryName}.azurecr.io/${ImageTag}"
    Write-Host "Tagging image as: $acrImage" -ForegroundColor Cyan
    docker tag $ImageTag $acrImage
    
    Write-Host "Pushing to ACR..." -ForegroundColor Green
    docker push $acrImage
    
    Write-Host ""
    Write-Host "Image pushed successfully!" -ForegroundColor Green
    Write-Host "ACR Image: $acrImage" -ForegroundColor Yellow
    
} elseif ($RegistryType -eq "dockerhub") {
    if ([string]::IsNullOrEmpty($DockerHubUsername)) {
        Write-Host "Error: DockerHubUsername is required for Docker Hub" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "Logging in to Docker Hub..." -ForegroundColor Cyan
    docker login
    
    $dockerhubImage = "${DockerHubUsername}/${ImageTag}"
    Write-Host "Tagging image as: $dockerhubImage" -ForegroundColor Cyan
    docker tag $ImageTag $dockerhubImage
    
    Write-Host "Pushing to Docker Hub..." -ForegroundColor Green
    docker push $dockerhubImage
    
    Write-Host ""
    Write-Host "Image pushed successfully!" -ForegroundColor Green
    Write-Host "Docker Hub Image: $dockerhubImage" -ForegroundColor Yellow
}

if (-not [string]::IsNullOrEmpty($NewTag)) {
    Write-Host ""
    Write-Host "Tagging with additional tag: $NewTag" -ForegroundColor Cyan
    docker tag $ImageTag $NewTag
    docker push $NewTag
}