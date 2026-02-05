#!/bin/bash

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Deployed Projects ===${NC}\n"

# Check projects in /var/www
PROJECT_COUNT=0
for project in /var/www/*/; do
    if [ -d "$project" ] && [ -f "$project/artisan" ]; then
        PROJECT_COUNT=$((PROJECT_COUNT + 1))
        PROJECT_NAME=$(basename "$project")
        
        # Find associated domain
        DOMAIN=""
        for site in /etc/nginx/sites-available/*; do
            if [ -f "$site" ]; then
                if grep -q "$project" "$site"; then
                    DOMAIN=$(grep "server_name" "$site" | head -1 | awk '{print $2}' | sed 's/;//')
                    break
                fi
            fi
        done
        
        # Get project size
        SIZE=$(du -sh "$project" | cut -f1)
        
        echo -e "${GREEN}[$PROJECT_COUNT] $PROJECT_NAME${NC}"
        echo -e "    Path: $project"
        echo -e "    Domain: ${YELLOW}$DOMAIN${NC}"
        echo -e "    Size: $SIZE"
        echo ""
    fi
done

if [ $PROJECT_COUNT -eq 0 ]; then
    echo -e "${YELLOW}No Laravel projects found in /var/www${NC}"
fi

echo -e "${BLUE}Total projects: $PROJECT_COUNT${NC}"
