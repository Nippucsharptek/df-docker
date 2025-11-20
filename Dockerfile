# Build arguments for versioning and configuration (before FROM for base image selection)
ARG BASE_IMAGE_REPO=df-base-img
ARG BASE_IMAGE_VERSION=v7-slim

# Use specific base image version for reproducibility
FROM ${BASE_IMAGE_REPO}:${BASE_IMAGE_VERSION}

# Redeclare build arguments for use in this build stage
ARG DREAMFACTORY_VERSION=7.1.0
ARG BRANCH=master
ARG BUILD_DATE=""
ARG VCS_REF=""
ARG VERSION=""

# Set maintainer and add metadata labels
LABEL maintainer="DreamFactory Team" \
      org.opencontainers.image.title="DreamFactory" \
      org.opencontainers.image.description="DreamFactory Docker container with PHP 8.3 and NGINX" \
      org.opencontainers.image.version="${VERSION:-${DREAMFACTORY_VERSION}}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.revision="${VCS_REF}" \
      org.opencontainers.image.vendor="DreamFactory Software" \
      org.opencontainers.image.url="https://dreamfactory.com/" \
      org.opencontainers.image.documentation="https://wiki.dreamfactory.com" \
      org.opencontainers.image.source="https://github.com/dreamfactorysoftware/dreamfactory" \
      com.dreamfactory.version="${DREAMFACTORY_VERSION}" \
      com.dreamfactory.branch="${BRANCH}"

# Security: Run as non-root user where possible
USER root

# Configure Nginx
COPY dreamfactory.conf /etc/nginx/sites-available/dreamfactory.conf

# Get DreamFactory with specific branch/tag for reproducibility
ARG DREAMFACTORY_REPO=https://github.com/dreamfactorysoftware/dreamfactory.git
RUN set -eux; \
    apt-get update && apt-get install -y --no-install-recommends git ca-certificates && \
    git clone --branch ${BRANCH} --depth 1 ${DREAMFACTORY_REPO} /opt/dreamfactory && \
    rm -rf /opt/dreamfactory/.git && \
    apt-get purge -y git && \
    apt-get autoremove -y && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

WORKDIR /opt/dreamfactory

# Create storage structure and set permissions in a single layer
RUN set -eux; \
    mkdir -p /opt/dreamfactory/storage/app \
        /opt/dreamfactory/storage/framework/cache \
        /opt/dreamfactory/storage/framework/sessions \
        /opt/dreamfactory/storage/framework/views \
        /opt/dreamfactory/storage/logs \
        /opt/dreamfactory/bootstrap/cache && \
    chown -R www-data:www-data /opt/dreamfactory/storage \
        /opt/dreamfactory/bootstrap/cache && \
    chmod -R 775 /opt/dreamfactory/storage \
        /opt/dreamfactory/bootstrap/cache

# Install Composer dependencies with aggressive cleanup for size optimization
RUN set -eux; \
    composer clear-cache && \
    COMPOSER_MEMORY_LIMIT=-1 composer install --no-dev --ignore-platform-reqs --no-scripts --no-interaction --prefer-dist && \
    COMPOSER_MEMORY_LIMIT=-1 composer install --no-dev --ignore-platform-reqs --no-interaction --prefer-dist && \
    php artisan df:env --db_connection=sqlite --df_install=Docker && \
    rm -rf /root/.composer/cache && \
    find /opt/dreamfactory/vendor -type d -name "tests" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "test" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "Tests" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "docs" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "doc" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "documentation" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "examples" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name "example" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type f -name "*.md" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type f -name "*.txt" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type f -name "LICENSE*" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type f -name "CHANGELOG*" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type f -name "*.json" ! -name "composer.json" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type f -name ".gitignore" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -name ".git" -exec rm -rf {} + 2>/dev/null || true && \
    rm -rf /opt/dreamfactory/docs /opt/dreamfactory/examples /opt/dreamfactory/tests 2>/dev/null || true && \
    find /opt/dreamfactory -maxdepth 1 -type f -name "*.md" -delete 2>/dev/null || true && \
    find /opt/dreamfactory -type d -name "node_modules" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt/dreamfactory -type f -name "*.php~" -delete 2>/dev/null || true && \
    find /opt/dreamfactory/vendor -type d -empty -delete 2>/dev/null || true && \
    chown -R www-data:www-data /opt/dreamfactory && \
    rm -f /etc/nginx/sites-enabled/default && \
    rm -rf /tmp/* /var/tmp/*

# Copy entrypoint and healthcheck scripts
COPY docker-entrypoint.sh /docker-entrypoint.sh
COPY healthcheck.sh /healthcheck.sh

# Set proper permissions and configure logging
RUN set -eux; \
    chmod +x /docker-entrypoint.sh /healthcheck.sh && \
    ln -sf /dev/stderr /var/log/nginx/error.log && \
    chown www-data:www-data /docker-entrypoint.sh /healthcheck.sh

# Final aggressive cleanup to reduce image size
RUN set -eux; \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* /root/.cache && \
    find /usr/share/locale -mindepth 1 -maxdepth 1 ! -name 'en*' ! -name 'C' -exec rm -rf {} + 2>/dev/null || true && \
    rm -rf /usr/share/man/* 2>/dev/null || true && \
    rm -rf /usr/share/info/* 2>/dev/null || true && \
    find /usr/share/doc -type f ! -name copyright -delete 2>/dev/null || true && \
    find /usr/share/doc -empty -type d -delete 2>/dev/null || true && \
    find /opt -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true && \
    find /opt -type f -name "*.pyc" -delete 2>/dev/null || true

# Security: Add healthcheck
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD /healthcheck.sh

# Expose port
EXPOSE 80

# Use exec form for better signal handling
CMD ["/docker-entrypoint.sh"]