#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}=== Laravel Project Deployment ===${NC}\n"

read -p "Select Ubuntu version (22.04 or latest): " UBUNTU_VERSION
read -p "Select environment (local/prod): " APP_ENV

if [[ "$APP_ENV" != "local" && "$APP_ENV" != "prod" ]]; then
    echo -e "${RED}Invalid environment. Use local or prod.${NC}"
    exit 1
fi

read -p "Enter GitHub repository URL (https://github.com/user/repo.git): " GIT_REPO
read -sp "Enter GitHub personal access token (press Enter to skip for public repos): " GIT_TOKEN
echo ""
read -p "Enter project name (folder name): " PROJECT_NAME

PROJECT_PATH="/var/www/$PROJECT_NAME"

if [[ "$UBUNTU_VERSION" == "22.04" ]]; then
    PHP_FPM_SOCKET="/var/run/php/php8.1-fpm.sock"
else
    read -p "Enter PHP version for FPM socket (example: 8.3): " PHP_VERSION
    PHP_FPM_SOCKET="/var/run/php/php${PHP_VERSION}-fpm.sock"
fi

if [[ "$APP_ENV" == "prod" ]]; then
    read -p "Enter your domain (e.g., example.com): " DOMAIN
    NGINX_SITE_NAME="$DOMAIN"
    SERVER_NAME="$DOMAIN www.$DOMAIN"
    NGINX_AVAILABLE="/etc/nginx/sites-available/$NGINX_SITE_NAME"
    NGINX_ENABLED="/etc/nginx/sites-enabled/$NGINX_SITE_NAME"
else
    DOMAIN="localhost"
    NGINX_SITE_NAME="$PROJECT_NAME.local"
    SERVER_NAME="localhost"
    NGINX_AVAILABLE="/etc/nginx/sites-available/$NGINX_SITE_NAME"
    NGINX_ENABLED="/etc/nginx/sites-enabled/$NGINX_SITE_NAME"
fi

echo -e "\n${BLUE}Starting deployment...${NC}\n"

echo -e "${GREEN}[1/9] Cloning repository...${NC}"
cd /var/www || exit 1

if [ -d "$PROJECT_PATH" ]; then
    echo -e "${RED}Project folder already exists: $PROJECT_PATH${NC}"
    exit 1
fi

if [ -n "$GIT_TOKEN" ]; then
    GIT_REPO_WITH_TOKEN=$(echo "$GIT_REPO" | sed "s#https://#https://$GIT_TOKEN@#")
    git clone "$GIT_REPO_WITH_TOKEN" "$PROJECT_NAME"
else
    git clone "$GIT_REPO" "$PROJECT_NAME"
fi

if [ $? -ne 0 ]; then
    echo -e "${RED}Failed to clone repository${NC}"
    exit 1
fi

echo -e "${GREEN}[2/9] Setting permissions...${NC}"
sudo chown -R $USER:www-data "$PROJECT_PATH"
sudo find "$PROJECT_PATH" -type f -exec chmod 644 {} \;
sudo find "$PROJECT_PATH" -type d -exec chmod 755 {} \;

echo -e "${GREEN}[3/9] Installing Composer dependencies...${NC}"
cd "$PROJECT_PATH" || exit 1
composer install --optimize-autoloader --no-dev

if [ $? -ne 0 ]; then
    echo -e "${RED}Composer install failed${NC}"
    exit 1
fi

echo -e "${GREEN}[4/9] Setting up .env file...${NC}"
if [ ! -f .env ]; then
    cp .env.example .env
fi

if grep -q "^APP_ENV=" .env; then
    sed -i "s/^APP_ENV=.*/APP_ENV=$APP_ENV/" .env
else
    echo "APP_ENV=$APP_ENV" >> .env
fi

if grep -q "^APP_URL=" .env; then
    if [ "$APP_ENV" == "prod" ]; then
        sed -i "s#^APP_URL=.*#APP_URL=http://$DOMAIN#" .env
    else
        sed -i "s#^APP_URL=.*#APP_URL=http://localhost/$PROJECT_NAME#" .env
    fi
else
    if [ "$APP_ENV" == "prod" ]; then
        echo "APP_URL=http://$DOMAIN" >> .env
    else
        echo "APP_URL=http://localhost/$PROJECT_NAME" >> .env
    fi
fi

php artisan key:generate

echo -e "${GREEN}[5/9] Setting Laravel writable permissions...${NC}"
sudo chown -R www-data:www-data "$PROJECT_PATH/storage" "$PROJECT_PATH/bootstrap/cache"
sudo chmod -R 775 "$PROJECT_PATH/storage" "$PROJECT_PATH/bootstrap/cache"

echo -e "${GREEN}[6/9] Creating Nginx configuration...${NC}"

if [ "$APP_ENV" == "prod" ]; then
sudo tee "$NGINX_AVAILABLE" > /dev/null <<EOF
server {
    listen 80;
    server_name $SERVER_NAME;
    root $PROJECT_PATH/public;

    index index.php index.html;
    charset utf-8;

    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location = /favicon.ico { access_log off; log_not_found off; }
    location = /robots.txt { access_log off; log_not_found off; }

    error_page 404 /index.php;

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:$PHP_FPM_SOCKET;
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
    }

    location ~ /\.(?!well-known).* {
        deny all;
    }
}
EOF
else
sudo tee "$NGINX_AVAILABLE" > /dev/null <<EOF
server {
    listen 80;
    server_name localhost;
    root $PROJECT_PATH/public;

    index index.php index.html;
    charset utf-8;

    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";

    location /$PROJECT_NAME {
        alias $PROJECT_PATH/public;
        try_files \$uri \$uri/ @${PROJECT_NAME}_rewrite;
    }

    location @${PROJECT_NAME}_rewrite {
        rewrite ^/$PROJECT_NAME/(.*)$ /index.php?\$query_string last;
    }

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:$PHP_FPM_SOCKET;
        fastcgi_param SCRIPT_FILENAME $PROJECT_PATH/public/index.php;
    }

    location ~ /\.(?!well-known).* {
        deny all;
    }
}
EOF
fi

echo -e "${GREEN}[7/9] Enabling site...${NC}"
sudo ln -sf "$NGINX_AVAILABLE" "$NGINX_ENABLED"

echo -e "${GREEN}[8/9] Testing Nginx...${NC}"
sudo nginx -t
if [ $? -ne 0 ]; then
    echo -e "${RED}Nginx configuration test failed${NC}"
    exit 1
fi

echo -e "${GREEN}[9/9] Reloading services...${NC}"
sudo systemctl reload nginx
sudo systemctl restart php$(basename "$PHP_FPM_SOCKET" | sed 's/php\([0-9.]*\)-fpm.sock/\1/')-fpm 2>/dev/null || true

read -p "Do you want to create a MySQL database? (y/n): " CREATE_DB
if [ "$CREATE_DB" = "y" ]; then
    read -p "Enter database name: " DB_NAME
    read -p "Enter database username: " DB_USER
    read -sp "Enter database password: " DB_PASS
    echo ""

    sudo mysql -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\`;"
    sudo mysql -e "CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';"
    sudo mysql -e "GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'localhost';"
    sudo mysql -e "FLUSH PRIVILEGES;"

    echo -e "${GREEN}Database created successfully${NC}"
fi

echo -e "\n${GREEN}=== Deployment Complete ===${NC}"
echo -e "${BLUE}Environment:${NC} $APP_ENV"
echo -e "${BLUE}Ubuntu:${NC} $UBUNTU_VERSION"
echo -e "${BLUE}Project Path:${NC} $PROJECT_PATH"
echo -e "${BLUE}PHP-FPM Socket:${NC} $PHP_FPM_SOCKET"

if [ "$APP_ENV" == "prod" ]; then
    echo -e "${BLUE}URL:${NC} http://$DOMAIN"
    echo "Next: sudo certbot --nginx -d $DOMAIN -d www.$DOMAIN"
else
    echo -e "${BLUE}URL:${NC} http://localhost/$PROJECT_NAME"
fi

echo "Next:"
echo "1. Update .env file: nano $PROJECT_PATH/.env"
echo "2. Run migrations: cd $PROJECT_PATH && php artisan migrate" 
