# cp_script_site

Laravel project deployment automation scripts for autos rapid deployment with Nginx and MySQL.

## Installation

### Option 1: Using curl (Recommended)
```bash
sudo curl -fsSL https://raw.githubusercontent.com/hboudanes/cp_script_site/main/install.sh | bash
```

### Option 2: Using wget
```bash
sudo wget -qO- https://raw.githubusercontent.com/hboudanes/cp_script_site/main/install.sh | bash
```

### Option 3: Manual Installation
```bash
git clone https://github.com/hboudanes/cp_script_site.git
cd cp_script_site
sudo chmod +x *.sh
sudo cp pr-create.sh /usr/local/bin/pr-create
sudo cp pr-list.sh /usr/local/bin/pr-list
sudo ln -s /usr/local/bin/pr-create /usr/local/bin/pr:create
sudo ln -s /usr/local/bin/pr-list /usr/local/bin/pr:list
```

## Usage

Once installed, you can use these commands from anywhere:

### Deploy a new Laravel project
```bash
sudo pr:create
```
The script will prompt you for:
- Domain name
- GitHub repository URL
- GitHub token (optional, for private repos)
- Project name
- Database credentials (optional)

### List all deployed projects
```bash
pr:list
```

## What it does

**pr:create** automates the following steps:
1. Clones your Laravel repository
2. Sets proper permissions
3. Installs Composer dependencies
4. Creates .env file and generates app key
5. Sets storage permissions
6. Creates Nginx configuration
7. Enables the site and reloads Nginx
8. Creates MySQL database (optional)

**pr:list** shows:
- All deployed Laravel projects
- Associated domains
- Project paths
- Project sizes

## Requirements

- Ubuntu/Debian-based system
- Nginx
- PHP 8.3+ with FPM
- Composer
- MySQL (if using database creation feature)
- Git
- sudo access