#!/bin/sh
# Simple healthcheck script for DreamFactory container
# Checks if nginx is responding on port 80

if php -r "try { \$r = @file_get_contents('http://localhost/', false, stream_context_create(['http' => ['timeout' => 5]])); exit(\$r !== false ? 0 : 1); } catch (Exception \$e) { exit(1); }"; then
    exit 0
else
    exit 1
fi




