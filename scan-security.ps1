# Security scanning script for Docker images
param(
    [string]$ImageName = "dreamfactory/df-docker:7.1.0",
    [string]$Scanner = "trivy"  # "trivy" or "docker-scout"
)

Write-Host "Scanning image: $ImageName" -ForegroundColor Green
Write-Host "Scanner: $Scanner" -ForegroundColor Cyan
Write-Host ""

if ($Scanner -eq "trivy") {
    # Check if trivy is installed
    $trivyInstalled = Get-Command trivy -ErrorAction SilentlyContinue
    if (-not $trivyInstalled) {
        Write-Host "Trivy not found. Install from: https://github.com/aquasecurity/trivy" -ForegroundColor Yellow
        Write-Host "Or use Docker Scout instead: .\scan-security.ps1 -Scanner docker-scout" -ForegroundColor Yellow
        exit 1
    }
    
    Write-Host "Running Trivy vulnerability scan..." -ForegroundColor Green
    trivy image --severity HIGH,CRITICAL $ImageName
    trivy image --format json --output trivy-report.json $ImageName
    Write-Host ""
    Write-Host "Full report saved to: trivy-report.json" -ForegroundColor Green
    
} elseif ($Scanner -eq "docker-scout") {
    Write-Host "Running Docker Scout vulnerability scan..." -ForegroundColor Green
    docker scout cves $ImageName
    docker scout recommendations $ImageName
} else {
    Write-Host "Unknown scanner: $Scanner" -ForegroundColor Red
    Write-Host "Available scanners: trivy, docker-scout" -ForegroundColor Yellow
    exit 1
}