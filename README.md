# HiSTB SDK 构建环境

`histb-sdk-build-env` 是用于构建旧版海思 HiSTB SDK 的独立容器化环境。

它面向使用 Debian、Ubuntu 或其他现代 Linux 发行版的开发者，通过 Podman 或
Docker 提供 SDK 所需的 Ubuntu 14.04、GNU make 3.81、旧版 ncurses 和其他宿主
工具，避免：

- 修改宿主机的 `/bin/sh`
- 在 Debian 13 等新系统上安装 2014 年的编译依赖
- 更改原始 SDK 的脚本和源码
- 让宿主机工具链版本影响重复构建结果

> 本仓库只包含构建容器和辅助脚本，不包含 HiSTB SDK、内核源码、交叉工具链或
> SDK 生成物。

## 支持的 SDK 基线

仓库当前用于以下 SDK 布局：

- HiSilicon HiSTB Linux SDK
- Linux 4.4.35
- 32 位 ARM
- SDK 自带的 `arm-histbv320-linux` 交叉工具链
- 以 `cfg.mak` 中的芯片和输出目录配置为准

不同芯片配置仍可使用同一容器，但需要先在 SDK 中选择正确的 `cfg.mak`。

## 原理

脚本将 SDK 根目录以卷的形式挂载到容器内的 `/sdk`：

```text
宿主机 SDK 根目录
└── build-env/                  # 本仓库

容器
└── /sdk/                       # 指向宿主机 SDK 根目录
```

容器会自动加载 `/sdk/env.sh`，因此 SDK 自带的交叉编译器和镜像生成工具会被
加入 `PATH`。所有编译结果仍写回宿主机 SDK 的 `out/` 目录。

## 宿主机要求

- Linux 宿主机
- Podman（推荐）或 Docker
- 至少 2 GB 内存；完整编译建议 4 GB 以上
- 足够的磁盘空间，完整构建建议预留 20 GB 以上
- SDK 已完整解压，且包含交叉工具链和 `third_party/open_source`

检查宿主机容器运行时：

```bash
podman --version
# 或
docker --version
```

## 仓库位置

### 推荐：放在 SDK 根目录

```text
HiSTBLinuxV100R005C00SPC060_061/
├── Makefile
├── env.sh
├── source/
├── tools/
└── histb-sdk-build-env/
```

克隆：

```bash
cd /path/to/HiSTBLinuxV100R005C00SPC060_061
git clone https://github.com/rayniel/histb-sdk-build-env.git
```

也可以把本仓库放在 SDK 以外的位置，并通过 `SDK_DIR` 指定 SDK 根目录：

```bash
SDK_DIR=/path/to/HiSTBLinuxV100R005C00SPC060_061 \
  ./histb-sdk-build-env/run.sh
```

## 安装 Podman

Debian/Ubuntu 可运行仓库提供的脚本：

```bash
./install-runtime.sh
```

该脚本只安装宿主机的 Podman 和 Git；旧版 GCC、make、ncurses 等编译工具只安装
在容器内部。

如果系统使用其他包管理器，请自行安装 Podman 或 Docker。

## 构建镜像

```bash
./run.sh --build-image
```

脚本会构建名为 `histb-sdk:trusty` 的本地镜像，并安装：

- Ubuntu 14.04 用户空间
- GNU make 3.81
- GCC/G++ 4.8 宿主机工具
- bison、flex、gettext、bc
- zlib、ncurses、xz
- SDK 常用的 shell、归档和源码构建工具

可以通过环境变量更换镜像名称：

```bash
HISTB_IMAGE=histb-sdk:local ./run.sh --build-image
```

## 验证构建环境

```bash
./run.sh /build-env/check.sh
```

`run.sh` 会把本仓库以只读方式挂载到容器的 `/build-env`，因此仓库名称和位置
不会影响自检命令。如果需要手工检查，可进入容器：

```bash
./run.sh --shell
```

也可以由宿主机观察到以下关键信息：

```text
arm-histbv320-linux-gcc ... 4.9.4
GNU Make 3.81
HiSTB build environment is ready.
```

## 编译完整 SDK

### 1. 选择芯片配置

在 SDK 根目录中，根据目标板复制对应配置。示例：

```bash
cp configs/hi3798mv100/<board>_cfg.mak cfg.mak
```

请将 `<board>` 替换成实际板卡配置；修改 `cfg.mak` 前应确认芯片、DDR、启动
方式、存储介质和输出目录。

### 2. 准备内核源码

```bash
./histb-sdk-build-env/run.sh make -C source/kernel prepare
```

`prepare` 会完成以下操作：

- 从 `third_party/open_source/linux-*.tar.gz` 解压上游源码
- 将 `source/kernel/linux-*.y.patch` 覆盖到内核源码树
- 应用板级 defconfig
- 执行 `oldconfig`
- 创建 SDK 所需的驱动符号链接

### 3. 完整编译

```bash
JOBS=2 ./histb-sdk-build-env/run.sh --build
```

如果不传入命令，`run.sh` 默认执行：

```bash
make build
```

当内核源码已经解压时，`--build` 和默认命令会自动跳过 SDK 会重置配置和覆盖
源码的内核 `prepare` 目标；如果 `.config` 缺失，它们只重新加载 defconfig，不会
重新复制 patch tree。只有首次构建、源码目录完全不存在时才执行 SDK 原始的
`prepare`。

根据宿主机负载调整并行任务数：

```bash
JOBS=4 ./histb-sdk-build-env/run.sh --build
```

## 只编译内核

```bash
./histb-sdk-build-env/run.sh --kernel-build -j 2
```

常见的内核清理：

```bash
./histb-sdk-build-env/run.sh make -C source/kernel clean
```

## 配置内核并保留选择

使用仓库封装的菜单配置：

```bash
./histb-sdk-build-env/run.sh --kernel-menuconfig
```

原 SDK 的 `menuconfig` 依赖 `prepare`，每次都会重新执行板级 defconfig 并清空
输出目录中已有的 `.config`。封装命令只在源码目录完全不存在时执行一次
`prepare`；已有源码但缺少 `.config` 时只加载 defconfig，不会覆盖源码。之后
进入菜单时由 `bin/make` 自动跳过内核 `prepare`。

配置完成后，使用下列命令编译，它们也会保留 `.config`：

```bash
./histb-sdk-build-env/run.sh --kernel-build -j 2
./histb-sdk-build-env/run.sh --build -j 2
```

不要在已配置完成后改用下面的原始命令，否则 SDK 仍会再次执行 `prepare`：

```bash
./histb-sdk-build-env/run.sh make -C source/kernel menuconfig
./histb-sdk-build-env/run.sh make -C source/kernel all
```

如果确实要恢复板级默认配置，使用下面的命令。它只重建 `.config`，不会重新复制
patch tree：

```bash
./histb-sdk-build-env/run.sh --kernel-resetconfig
```

## 避免 patch 目录覆盖内核源码修改

原 SDK 的 `prepare` 并非只生成配置，它还会执行：

```text
cp -rfp source/kernel/linux-4.4.y.patch/* source/kernel/linux-4.4.y/
```

当前补丁树包含约 2010 个文件。只要运行原始 `prepare`，其中的驱动、Kconfig、
Makefile、defconfig 和板级代码都会覆盖工作源码树中的同名文件。

仓库封装的 `--kernel-menuconfig`、`--kernel-build` 和 `--build` 只在源码目录
完全不存在时执行一次 `prepare`。若只是 `.config` 缺失，则直接加载当前源码树
内的 defconfig，不会复制 `linux-*.patch`。源码树存在后，`bin/make` 包装器只对
`source/kernel` 子目录加入 `-o prepare`，不会跳过 boot、sample 等组件自己的
`prepare` 目标。

检查工作内核树是否存在与 patch tree 不同、会被下次 `prepare` 覆盖的文件：

```bash
./histb-sdk-build-env/run.sh --kernel-check-patch
```

命令返回非零时会列出相对路径。检查通过后，`--kernel-build` 不会触碰这些
源码文件。

不要执行下面的命令来刷新补丁，因为它会覆盖本地源码修改：

```bash
make -C source/kernel prepare
```

若只是菜单配置出现问题，应删除/恢复 `.config`，不要重做整个 patch overlay。

## 备份和恢复内核配置

保存当前输出目录的 `.config`：

```bash
./histb-sdk-build-env/run.sh --kernel-saveconfig build-env/hi3798mv100.config
```

清理输出目录或切换配置后恢复：

```bash
./histb-sdk-build-env/run.sh --kernel-restoreconfig \
  build-env/hi3798mv100.config
```

保存路径相对于 SDK 根目录。建议把稳定配置放入独立的配置仓库；不要在本公开
仓库中保存包含未授权内部路径、签名或产品信息的配置。

## 进入容器

```bash
./histb-sdk-build-env/run.sh --shell
```

容器启动时已经执行：

```bash
cd /sdk
source ./env.sh
```

因此可直接使用：

```bash
arm-histbv320-linux-gcc --version
make help
```

也可以执行任意构建命令：

```bash
./histb-sdk-build-env/run.sh make hiboot
./histb-sdk-build-env/run.sh make rootbox
```

## 指定 SDK 路径

当本仓库不位于 SDK 根目录时，设置 `SDK_DIR`：

```bash
SDK_DIR=/srv/histb/HiSTBLinuxV100R005C00SPC060_061 \
  ./run.sh /build-env/check.sh
```

## 运行时选择

脚本按以下顺序选择运行时：

1. Podman
2. Docker

Podman 使用 `--userns=keep-id`；Docker 使用当前宿主机 UID/GID，使新生成文件
尽量保持宿主机用户所有权。

## 常见问题

### `error: /sdk does not contain the HiSTB SDK`

SDK 路径错误或该目录缺少 `env.sh`。请设置正确的 `SDK_DIR`：

```bash
SDK_DIR=/绝对路径/HiSTBLinux... ./run.sh --shell
```

### `error: install Podman or Docker first`

宿主机没有容器运行时。Debian/Ubuntu 可运行：

```bash
./install-runtime.sh
```

### 镜像构建时 Ubuntu 仓库失败

Ubuntu 14.04 软件仓库已进入归档状态。先确认宿主机可访问：

- `archive.ubuntu.com`
- `security.ubuntu.com`

然后重新构建，不使用缓存的失败层：

```bash
podman build --no-cache -t histb-sdk:trusty .
```

若使用 Docker，将 `podman` 替换为 `docker`。

### `unexpected operator` 或原安装脚本报错

不要在宿主机执行原始 `server_install.sh`。它假设旧版 Ubuntu，并要求 `/bin/sh`
使用 Bash。容器内已经准备好匹配版本和 Bash 环境。

### 编译产物归属 root

默认脚本会映射当前 UID/GID。如果此前使用 root 方式运行过容器，先检查 `out/`
和解压后的内核源码目录权限。不要批量覆盖 SDK 目录的权限；只修复实际产生的
构建目录。

## 安全与注意事项

- SDK 会被以可写方式挂载，构建过程会解压源码并生成 `out/`。
- 构建前应备份重要的 `cfg.mak`、驱动修改和板级配置。
- 不要在镜像中放入许可证密钥、CA 私钥、证书、账号或访问令牌。
- 不要将 SDK 专有源码、预编译工具链或第三方受限代码提交到本仓库。
- 推荐先进行 `make -C source/kernel prepare`，再进行完整构建，以便区分源码
  准备问题和实际编译问题。

## 目录说明

```text
.
├── bin/
│   └── make             # 只保护 source/kernel 的 prepare 目标
├── Dockerfile           # Ubuntu 14.04 旧版宿主构建环境
├── entrypoint.sh        # 容器入口，检查并加载 SDK env.sh
├── run.sh               # Podman/Docker 启动与构建入口
├── check.sh             # make、依赖、交叉工具链自检
└── install-runtime.sh   # Debian/Ubuntu 宿主机 Podman 安装脚本
```

## 许可证

本仓库中的自有脚本和文档需要在公开前确认最终许可证。本文件不改变 SDK、
厂商源码、预编译工具链或第三方组件原有的授权条款。
