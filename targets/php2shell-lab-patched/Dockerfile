# Scenario 03 target: PHP 8.2.35 (fixed PHP2Shell) + OS packages upgraded.
# Version lives here so the patch is visible in the repository.
FROM php:8.2.35-apache
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*
