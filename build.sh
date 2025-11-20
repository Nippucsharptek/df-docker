#!/bin/bash
# Build script for DreamFactory Docker image with versioning and tagging

set -e

# Default values
DREAMFACTORY_VERSION="${DREAMFACTORY_VERSION:-7.x}"
BRANCH="${BRANCH:-master}"
BASE_IMAGE_REPO="${BASE_IMAGE_REPO:-df-base-img}"
BASE_IMAGE_VERSION="${BASE_IMAGE_VERSION:-v7-slim}"
IMAGE_NAME="${IMAGE_NAME:-dreamfactory/df-docker}"
REGISTRY="${REGISTRY:-}"
VERSION_TAG="${VERSION_TAG:-}"

# Get build metadata
BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')
VCS_REF=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")

# Determine version tag
if [ -z "$VERSION_TAG" ]; then
    if [ -n "$VCS_REF" ] && [ "$VCS_REF" != "unknown" ]; then
        VERSION_TAG="${DREAMFACTORY_VERSION}-${VCS_REF}"
    else
        VERSION_TAG="${DREAMFACTORY_VERSION}-$(date +%Y%m%d-%H%M%S)"
    fi
fi

# Build arguments
BUILD_ARGS="--build-arg DREAMFACTORY_VERSION=${DREAMFACTORY_VERSION}"
BUILD_ARGS="${BUILD_ARGS} --build-arg BRANCH=${BRANCH}"
BUILD_ARGS="${BUILD_ARGS} --build-arg BASE_IMAGE_REPO=${BASE_IMAGE_REPO}"
BUILD_ARGS="${BUILD_ARGS} --build-arg BASE_IMAGE_VERSION=${BASE_IMAGE_VERSION}"
BUILD_ARGS="${BUILD_ARGS} --build-arg BUILD_DATE=${BUILD_DATE}"
BUILD_ARGS="${BUILD_ARGS} --build-arg VCS_REF=${VCS_REF}"
BUILD_ARGS="${BUILD_ARGS} --build-arg VERSION=${VERSION_TAG}"

# Image tags
TAGS=()
if [ -n "$REGISTRY" ]; then
    FULL_IMAGE_NAME="${REGISTRY}/${IMAGE_NAME}"
else
    FULL_IMAGE_NAME="${IMAGE_NAME}"
fi

# Add tags (no implicit latest tag)
TAGS+=("${FULL_IMAGE_NAME}:${VERSION_TAG}")
TAGS+=("${FULL_IMAGE_NAME}:${DREAMFACTORY_VERSION}")
TAGS+=("${FULL_IMAGE_NAME}:v${DREAMFACTORY_VERSION}")

# Build the image
echo "Building DreamFactory Docker image..."
echo "Version: ${VERSION_TAG}"
echo "Branch: ${BRANCH}"
echo "Build Date: ${BUILD_DATE}"
echo "VCS Ref: ${VCS_REF}"

# Build with all tags
TAG_ARGS=""
for tag in "${TAGS[@]}"; do
    TAG_ARGS="${TAG_ARGS} -t ${tag}"
done

docker build ${BUILD_ARGS} ${TAG_ARGS} .

echo ""
echo "Build completed successfully!"
echo ""
echo "Image tags:"
for tag in "${TAGS[@]}"; do
    echo "  - ${tag}"
done
echo ""
echo "To run locally:"
echo "  docker run -d -p 80:80 ${TAGS[0]}"
echo ""
echo "To push to registry:"
for tag in "${TAGS[@]}"; do
    echo "  docker push ${tag}"
done


