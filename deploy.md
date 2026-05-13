# 概述
gerrit以docker容器部署在本地。启动gerrit容器服务后，通过浏览器访问gerrit服务。
grrit容器服务部署有两个方式：
- windows安装docker desktop部署。不做详细说明。
- wsl2 ubuntu24.04中使用podman部署。此文档主要说明方式。

wsl2中使用podman运行docker容器，相对更加轻量，wsl2 ubuntu24.04还可以在一个基本等同的Linux系统中做更多事情。如果仅运行gerrit容器服务，直接安装docker desktop也是一个不错的选择，使用docker desktop的部署，在下文的步骤3及后面的步骤是一样的。

使用grrit review代码方式，适用场景:
- 适合本地客制化开发跟踪第三方开发。
- 维护一个干净的主开发分支，功能开发在本地开发后，通过rebase整合后推送到gerrit审核后合入主分支。
  - gerrit可以辅助记录一些关键决策。
  - 保持主分支的干净
  - 适合多人开发。一个功能开发完成，本地rebase后合入主分支。类似github等仓库的PR。
  
# 部署步骤
## 1. 安装wsl2
### 1.1 安装ubuntu24.04子系统
```
# 安装wsl工具，一般情况默认式wsl2版本，如果windows系统较早，可能是wsl版本，推荐wsl2版本
wsl --install
# 查看wsl支持的在线安装系统
wsl.exe --list --online
# 安装ubuntu24.04
wsl.exe --install --distribution Ubuntu-24.04
```
其他细节，参考[WSL](https://learn.microsoft.com/zh-cn/windows/wsl/install)
### 1.2 配置source源
/etc/apt/sources.list.d/ubuntu.sources文件添加以下内容
```
Types: deb
URIs: http://cz.archive.ubuntu.com/ubuntu
Suites: noble-security
Components: main universe
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
```
/etc/apt/sources.list.d添加ali.list文件，文件内容
```
deb http://mirrors.aliyun.com/ubuntu/ noble main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ noble-security main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ noble-updates main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ noble-backports main restricted universe multiverse
deb http://mirrors.aliyun.com/ubuntu/ noble-proposed main restricted universe multiverse
```
### 1.3 更新apt缓存
```
sudo apt update
```
## 2. 安装及配置podman
podman是比docker更轻量和安全的docker容器管理工具。除开docker的一些高级功能，podman基本功能与docker相同。在安装了docker和podman的兼容层工具后，可以使用docker命令来管理podman容器。
### 2.1 安装podman
```
# 安装podman
sudo apt update
sudo apt install -y podman podman-docker
# 可选安装
sudo apt install -y podman-compose docker-compose docker-compose-v2
```
### 2.2 配置podman环境
~/.config/containers下，添加containers.conf和registries.conf文件，文件内容如下
```
DESKTOP-95JL9EJ:~/.config/containers$ cat containers.conf
[network]
network_backend = "netavark"
dns_enabled = true
DESKTOP-95JL9EJ:~/.config/containers$ cat registries.conf
# 取消之前配置的搜索顺序限制，恢复默认
unqualified-search-registries = ["docker.io"]

# 重点！为 docker.io 配置多个镜像加速地址
[[registry]]
prefix = "docker.io"
location = "docker.1ms.run"

[[registry]]
prefix = "docker.io"
location = "hub.rat.dev"

[[registry]]
prefix = "docker.io"
location = "docker.xuanyuan.me"

[[registry]]
prefix = "docker.io"
location = "docker.1panel.live"
```
### 2.3 重启子系统
在windows终端执行
```
wsl --shutdown
wsl
```
## 3.安装gerrit容器服务
### 3.1 创建gerrit目录及子目录
wsl ubuntu子系统中创建gerrit目录及子目录
```
mkdir ~/gerrit
mkdir -p ~/gerrit/gerrit_cache
mkdir -p ~/gerrit/gerrit_data
mkdir -p ~/gerrit/gerrit_db
mkdir -p ~/gerrit/gerrit_index
chmod -R 777 ~/gerrit/*
```
**注意：
** 如果**使用docker desktop部署gerrit容器服务**，依然创建gerrit目录及子目录，不再需要修改权限。需要**修改gerrit.bat部分内容**，如下：
1> 修改第一次启动gerrit容器服务的配置
```
# <你的路径>替换为在windows中的实际路径，如D:/（也可以写成//d）
docker run -d ^
      --name %CONTAINER_NAME% ^
      -p 8080:8080 ^
      -p 29418:29418 ^
      -v <你的路径>/gerrit/gerrit_data:/var/gerrit/git ^
      -v <你的路径>/gerrit/gerrit_db:/var/gerrit/db ^
      -v <你的路径>/gerrit/gerrit_index:/var/gerrit/index ^
      -v <你的路径>/gerrit/gerrit_cache:/var/gerrit/cache ^
      -e CANONICAL_WEB_URL=http://localhost:8080 ^
      docker.io/gerritcodereview/gerrit:latest
```
2> 将脚本中的`wsl docker`替换为`docker`
3> 其他内容不变
如果**在wsl ubuntu子系统中使用docker engine部署**，无需修改gerrit.bat脚本。

### 3.2 Windows中安装脚本及启动gerrit容器服务
**安装脚本**
```
# 创建命令目录
mkdir D:\\custom_cmd
# 复制gerrit.bat到custom_cmd目录
cp gerrit.bat D:\\custom_cmd
# 安装触发review的bat文件
cp sync_gerrit_review.bat D:\\custom_cmd
```
- 添加环境变量，将custom_cmd目录添加到环境变量Path中。

**启动gerrit容器服务**
重启windows终端，在命令行中执行
```
# 启动gerrit容器服务，如果第一次启动，会自动下载镜像，后续启动会直接启动容器
gerrit start
# 查看gerrit容器服务状态
gerrit status
# 查看gerrit容器服务日志
gerrit logs
```
**注意：** 如果在windows中使用docker desktop部署，按照**步骤3**中的描述修改gerrit.bat部分内容。

### 3.3检查gerrit容器服务配置
```
docker exec -it gerrit bash
```
配置文件位置：/var/gerrit/etc/gerrit.config（具体路径取决于镜像，通常是 /etc/gerrit.config 或 /var/gerrit/review_site/etc/gerrit.config）。
确保以下几项符合你的环境：
```ini
[gerrit]
    canonicalWebUrl = http://localhost:8080/   # 供浏览器访问
[sshd]
    listenAddress = *:29418
[httpd]
    listenUrl = http://*:8080/
[auth]
    type = DEVELOPMENT_BECOME_ANY_ACCOUNT   # 仅用于测试，生产环境请用 LDAP/HTTP 等
```
如果配置不同，可能是容器版本不同。一般情况下，如论配置是怎样的，不用修改配置。

### 3.4 创建gerrit账号
在gerrit网页中，创建一个gerrit review账号，用户名和密码任意设置，邮箱任意设置。
- 登录 http://localhost:8080
- 点击“New Account”
- 填写用户名和密码，邮箱任意设置。

**注意:** 具体账号登录后，右上角“Settings”图标旁边有一个用户图像按钮，在页面显示和背景色一样，导致无法被看见，可以正常点击，点击后根据需要操作。

## 4.配置gerrit服务
### 4.1 配置公钥
1. 生成ssh密钥对
```
ssh-keygen -t ed25519 -C "your_email@example.com"
```
2. 配置gerrit服务公钥
每一个用户都需要配置公钥，包括管理员账号。
   - 访问 http://localhost:8080
   - 登录（如果你是唯一用户，可以用 “Become” 选管理员账号）
   - 右上角头像 → Settings → SSH Public Keys → 粘贴你的公钥（id_ed25519.pub 的内容）
3. 配置ssh密钥路由
windows配置ssh公钥路由，打开C:\\Users\\<用户名>\\.ssh\\config文件，添加以下内容：
```
Host gerrit
  HostName localhost
  Port 29418
  IdentityFile C:\\Users\\binn\\.ssh\\id_ed25519
  IdentitiesOnly yes
  AddressFamily inet
```
- 注意：binn是windows用户名，根据实际情况修改。
- 不知道自己的用户名，可以在windows命令行中输入`whoami`命令查看，`desktop-95jl9ej\binn`，`binn`为用户名
4. 检查公钥是否配置成功
```
# ssh -p 29418 <用户名>@localhost
# 检查管理员账号
ssh -p 29418 admin@localhost
# 如果失败，查看详细信息
ssh -vvv -p 29418 Administrator@localhost
```
如果log中包含"Authenticated successfully"，说明公钥配置成功。

### 4.2 配置邮箱
每一个用户都需要配置邮箱，包括管理员账号。
```
# 查看邮箱配置
git config --global user.email
# 如果没有配置，配置邮箱
git config --global user.email "your_email@example.com"
```
- 访问 http://localhost:8080
- 登录（如果你是唯一用户，可以用 “Become” 选管理员账号）
- 右上角头像 → Settings → Email → 配置你的邮箱（your_email@example.com）
如果不配置，会导致无法推送审核代码到gerrit服务。

# 部署项目到gerrit服务
## 1.初始化已有项目代码到gerrit
### 1.1 本地仓库配置
```
# 启动gerrit容器服务
gerrit start
# 同步远端仓库代码
git checkout main
git pull origin main
git reset --hard origin/main
# 创建本地生成change-id的同步main分支的本地分支
git checkout -b gerrit-main
# 创建gerrit review后合入的分支
git checkout -b binn
# 如果本地已经存在binn分支，且有本地客制化提交，需要先rebase到main分支
git checkout binn
git rebase main
# 安装git hook，用于commit时生成change-ID
curl -o .git/hooks/commit-msg http://localhost:8080/tools/hooks/commit-msg
chmod +x .git/hooks/commit-msg
# 生成当前工作仓库的无工作空间的仓库
git clone --bare . ../zeroclaw.git
# 添加gerrit仓库。注意这里是使用在gerrit网页中提前创建的binn用户ssh路径
git remote add gerrit ssh://binn@localhost:29418/zeroclaw.git
（git remote add gerrit ssh://binn@localhost:29418/zeroclaw也可以）
# 配置同步开源软件分支
sync_gerrit_review zeroclaw
```
### 1.2 配置gerrit仓库
**网页创建项目仓库**
- 打开http://localhost:8080/页面，以admin账号登录
- 创建仓库zeroclaw：BROWSE->Repositories->Create Repository
  - Repository Name: zeroclaw
  - Default Branch: binn，这是客制化开发的主分支，用于合入本地客制化提交。可以是自己喜欢的任意名称。
  - 其他默认配置即可
  
**配置gerrit数据目录**
```bash
# 进入wsl子系统
wsl
cd ~/gerrit/gerrit_data
# 查看容器服务产生的文件权限
ls -l zeroclaw.git
# drwxr-xr-x 6 100999 100999 4096 May 12 09:32 zeroclaw.git
sudo rm -frv zeroclaw.git
# /mnt/f/python_programs/zeroclaw.git是windows下路径在wsl中的路径
sudo cp -frv /mnt/f/python_programs/zeroclaw.git ./
sudo chown -R 100999:100999 zeroclaw.git
```
在gerrit网页查看zeroclaw分支及内容和本地一致，可以删除除了binn分支意外的所有分支。这部分操作在gerrit网页中完成。
- 点击zeroclaw仓库，进入zeroclaw仓库页面。
- 点击“Delete Branch”按钮，删除除了binn分支以外的所有分支。
- 确认删除。

### 1.3 本地仓库同步gerrit仓库
```
git checkout binn
git fetch gerrit
git reset --hard gerrit/binn
# 如果在gerrit上删除了分支，删除本地缓存的多余分支
git remote prune gerrit
```
## 2. 新建项目到gerrit
如果创建一个项目，从零开始，在gerrit网页创建仓库后，本地执行
```
git clone "http://localhost:8080/zeroclaw"
# 安装git hook，用于commit时生成change-ID
curl -o .git/hooks/commit-msg http://localhost:8080/tools/hooks/commit-msg
chmod +x .git/hooks/commit-msg
# 其他分支按需创建，例如dev-binn
git checkout -b dev-binn
```
不需要执行 **"配置gerrit数据目录"** 步骤
# 日常review代码及开发
## 1. 提交代码到gerrit进行review
### 第一种情况：同步开源软件更新
```
git checkout main
git pull origin main
sync_gerrit_review zeroclaw
git push gerrit HEAD:refs/for/binn
```
### 第二种情况：客制化开发
```
git checkout dev-binn
git rebase binn
# 完成开发后，完成本地提交
# 提交到gerrit
git push gerrit HEAD:refs/for/binn
```
## 2.审核代码合入客制化开发分支
### 2.1 review代码
- 打开http://localhost:8080/
- 以amdin账号登录。其他账号登录review方式需要配置一些权限，各自探索。
- 进入review页面：CHANGES->open，任意点开一个
  - Relation chain：提交的依赖关系。审核顺序是从下到上，先审核提交早的代码，否则会出现代码无法合入。
  - Repo | Branch：显示当前审核的仓库和分支。
  - Riview：下面显示的是选定提交修改的文件列表。点击后可以查看具体内容，进行review，如果存在冲突可以编辑。
  - Review+2: 审核完成后，点击左上的”Review+2“按钮，确认审核。必须review+2后才能submit，非admin无法+2,因此不能submit。如果需要非admin+2和submit，需要更高级配置，这里不做赘述，本地个人开发使用，当前配置基本够用。
  - 点击”Submit“按钮，提交代码到需要合入的分支。
### 2.2 本地同步更新
```
# binn是客制化开发的主分支，用于gerrit中合入更新，本地不做任何提交
git checkout binn
# 同步gerrit仓库代码
git fetch gerrit/binn
# 确保本地分支和gerrit分支一致
git reset --hard gerrit/binn
```
# 问题记录
## 1.review页面无法正确显示被修改文件列表
该问题不影响实际代码审核，只是在review页面显示的文件列表与本地提交的文件列表不一致。可以进入具体commit查看修改进行审核，但不方便做冲突处理合并。
**解决方案：**
```
# windows终端执行
# 停止gerrit服务
gerrit stop
# wsl ubuntu子系统中执行
cd ~/gerrit/gerrit_index
#删除gerrit不正常关闭遗留的锁
sudo find . -name *.lock -delete
# 删除缓存
sudo rm -fr  ~/gerrit/gerrit_cache/*
# windows终端执行
# 启动gerrit服务
gerrit start
# wsl ubuntu子系统中执行
# 不用管异常
podman exec gerrit java -jar /var/gerrit/bin/gerrit.war reindex -d /var/gerrit
# 重启gerrit容器服务。也可以在windows终端执行gerrit restart
podman restart gerrit
```