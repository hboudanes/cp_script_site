#!/bin/bash

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

GITHUB_REPO="hboudanes/cp_script_site"
GITHUB_RAW_URL="https://raw.githubusercontent.com/$GITHUB_REPO/main"

echo -e "${BLUE}Installing Laravel Deployment Scripts...${NC}\n"

# Check if running with sudo
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}Error: This script must be run with sudo${NC}"
    exit 1
fi

# Download and install pr-create script
echo -e "${GREEN}[1/2] Installing pr:create script...${NC}"
curl -fsSL "$GITHUB_RAW_URL/pr-create.sh" -o /usr/local/bin/pr-create
chmod +x /usr/local/bin/pr-create
ln -sf /usr/local/bin/pr-create "/usr/local/bin/pr:create" 2>/dev/null

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ pr:create installed successfully${NC}"
else
    echo -e "${RED}✗ Failed to install pr:create${NC}"
    exit 1
fi

# Download and install pr-list script
echo -e "${GREEN}[2/2] Installing pr:list script...${NC}"
curl -fsSL "$GITHUB_RAW_URL/pr-list.sh" -o /usr/local/bin/pr-list
chmod +x /usr/local/bin/pr-list
ln -sf /usr/local/bin/pr-list "/usr/local/bin/pr:list" 2>/dev/null

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ pr:list installed successfully${NC}"
else
    echo -e "${RED}✗ Failed to install pr:list${NC}"
    exit 1
fi

echo -e "\n${GREEN}=== Installation Complete ===${NC}"
echo -e "${BLUE}You can now use:${NC}"
echo "  • sudo pr:create  - Deploy a new Laravel project"
echo "  • pr:list         - List all deployed projects"
