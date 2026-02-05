# cp_script_site

## Deployment Script
```
sudo nano /usr/local/bin/pr:create
```
## Paste this content:
```
#!/bin/bash

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Laravel Project Deployment ===${NC}\n"

# Prompt for domain
read -p "Enter your domain (e.g., example.com): " DOMAIN

# Prompt for GitHub repository
read -p "Enter GitHub repository URL (https://github.com/user/repo.git): " GIT_REPO

# Prompt for GitHub token (optional, for private repos)
read -sp "Enter GitHub personal access token (press Enter to skip for public repos): " GIT_TOKEN
echo ""

# Prompt for project name
read -p "Enter project name (will be used as folder name): " PROJECT_NAME

# Set paths
PROJECT_PATH="/var/www/$PROJECT_NAME"
NGINX_AVAILABLE="/etc/nginx/sites-available/$DOMAIN"
NGINX_ENABLED="/etc/nginx/sites-enabled/$DOMAIN"

echo -e "\n${BLUE}Starting deployment...${NC}\n"

# Clone repository
echo -e "${GREEN}[1/8] Cloning repository...${NC}"
cd /var/www

if [ -n "$GIT_TOKEN" ]; then
    # Clone with token for private repos
    GIT_REPO_WITH_TOKEN=$(echo $GIT_REPO | sed "s/https:\/\//https:\/\/$GIT_TOKEN@/")
    git clone $GIT_REPO_WITH_TOKEN $PROJECT_NAME
else
    git clone $GIT_REPO $PROJECT_NAME
fi

if [ $? -ne 0 ]; then
    echo -e "${RED}Failed to clone repository${NC}"
    exit 1
fi

# Set permissions
echo -e "${GREEN}[2/8] Setting permissions...${NC}"
sudo chown -R www-data:www-data $PROJECT_PATH
sudo chmod -R 755 $PROJECT_PATH

# Install Composer dependencies
echo -e "${GREEN}[3/8] Installing Composer dependencies...${NC}"
cd $PROJECT_PATH
composer install --optimize-autoloader --no-dev

# Setup .env file
echo -e "${GREEN}[4/8] Setting up .env file...${NC}"
if [ ! -f .env ]; then
    cp .env.example .env
    php artisan key:generate
fi

# Set storage permissions
echo -e "${GREEN}[5/8] Setting storage permissions...${NC}"
sudo chmod -R 775 $PROJECT_PATH/storage $PROJECT_PATH/bootstrap/cache

# Create Nginx configuration
echo -e "${GREEN}[6/8] Creating Nginx configuration...${NC}"
sudo tee $NGINX_AVAILABLE > /dev/null <<EOF
server {
    listen 80;
    server_name $DOMAIN www.$DOMAIN;
    root $PROJECT_PATH/public;
    
    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";
    
    index index.php index.html;
    charset utf-8;
    
    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }
    
    location = /favicon.ico { access_log off; log_not_found off; }
    location = /robots.txt  { access_log off; log_not_found off; }
    
    error_page 404 /index.php;
    
    location ~ \.php$ {
        fastcgi_pass unix:/var/run/php/php8.3-fpm.sock;
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
        include fastcgi_params;
    }
    
    location ~ /\.(?!well-known).* {
        deny all;
    }
}
EOF

# Enable site
echo -e "${GREEN}[7/8] Enabling site...${NC}"
sudo ln -s $NGINX_AVAILABLE $NGINX_ENABLED

# Test and reload Nginx
sudo nginx -t
if [ $? -eq 0 ]; then
    sudo systemctl reload nginx
    echo -e "${GREEN}[8/8] Nginx reloaded successfully${NC}"
else
    echo -e "${RED}Nginx configuration test failed${NC}"
    exit 1
fi

# Create database (optional)
read -p "Do you want to create a MySQL database? (y/n): " CREATE_DB
if [ "$CREATE_DB" = "y" ]; then
    read -p "Enter database name: " DB_NAME
    read -p "Enter database username: " DB_USER
    read -sp "Enter database password: " DB_PASS
    echo ""
    
    sudo mysql -e "CREATE DATABASE IF NOT EXISTS $DB_NAME;"
    sudo mysql -e "CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';"
    sudo mysql -e "GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost';"
    sudo mysql -e "FLUSH PRIVILEGES;"
    
    echo -e "${GREEN}Database created successfully${NC}"
    echo -e "${BLUE}Update your .env file with these credentials${NC}"
fi

echo -e "\n${GREEN}=== Deployment Complete ===${NC}"
echo -e "${BLUE}Domain:${NC} $DOMAIN"
echo -e "${BLUE}Project Path:${NC} $PROJECT_PATH"
echo -e "${BLUE}Next steps:${NC}"
echo "1. Update .env file: nano $PROJECT_PATH/.env"
echo "2. Run migrations: cd $PROJECT_PATH && php artisan migrate"
echo "3. Install SSL: sudo certbot --nginx -d $DOMAIN -d www.$DOMAIN"
echo -e "\nYour site is accessible at: http://$DOMAIN"

```
## Create the List Script
```
sudo nano /usr/local/bin/pr:list
```
Paste this content:
```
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

```
### Make both scripts executable
```
sudo chmod +x /usr/local/bin/pr:create
sudo chmod +x /usr/local/bin/pr:list
```
Now you can use these commands from anywhere:

#### Deploy a new project
```
sudo pr:create
```
##### List all projects
```
pr:list
```