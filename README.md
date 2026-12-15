# visionary-nixos

单主机 NixOS Flake 配置，主机名 `visionary-computer`，用户 `visionary`，架构 `x86_64-linux`。
系统级配置与用户级配置（home-manager）统一声明式管理，所有注释使用简体中文。

## 特性

- **桌面环境**：niri（Wayland 平铺合成器）+ Noctalia shell（状态栏/Dock/锁屏/控制中心）+ SDDM（Qt6 + Candy 主题，kwin 合成器，默认会话 niri）
- **输入法**：fcitx5（Wayland 前端，云拼音百度源，含萌娘百科/中文维基词库 overlay）
- **终端与 Shell**：kitty + fish + starship（Catppuccin 主题），现代 CLI 替代（`grep` → `rg`、`ls` → `eza`、`cd` → `zoxide`、`df/du` → `duf`）
- **文件管理**：Dolphin（GUI，含 ark/KIO 全家桶）+ yazi（终端 TUI，带 PDF/视频/图片/压缩包预览）
- **开发工具**：VSCode（Wayland IME + 微软 CDN 绕过）、opencode（AI 助手，常驻 server 服务）、Neovim（clangd LSP + lldb-dap 调试 + clang-format）、lazygit（TUI Git）、delta（Git diff 左右分栏）、全套 LSP（nix/nil、gopls、zls、typescript、lua、python 等）
- **网络与远程**：NetworkManager、OpenSSH、wayvnc 远程桌面（VNC，端口 5900）、Clash Verge Rev（mihomo 内核，TUN 模式）
- **服务**：ddns-go（阿里云 DDNS，IPv4/IPv6 双栈）、opencode server（端口 4096）、DeepSeek Harness Web（端口 3080，仅 loopback）、frpc + frpc-web（frp 客户端及本地 Web 管理面板）
- **硬件与系统**：AMD CPU/核显（nixos-hardware）、Mesa 图形栈、PipeWire 音频、蓝牙（overskride）、禁用睡眠
- **游戏**：Steam（gamescope 会话）+ Lutris + MangoHud
- **Nix 优化**：清华/ISCAS 镜像源（flake `nixConfig` + 系统级；首次部署需 `--accept-flake-config`）、自动 GC（14 天）、每周自动升级、500MB 下载缓冲、store 自动优化

## 快速开始

部署/重建（首次建议加 `--accept-flake-config`，让 `flake.nix` 的 `nixConfig` 国内镜像在系统 nix.conf 生效前即可用）：

```bash
# 首次部署
sudo nixos-rebuild switch --accept-flake-config --flake .
# 之后：accept-flake-config 已写入 /etc/nix/nix.conf，无需再加
sudo nixos-rebuild switch --flake .
```

纯语法检查（求值整个系统配置，不需要 root）：

```bash
nix flake check --no-build
```

> 纯模式只读取 git 已跟踪的文件。新增文件若尚未 `git add`，`nix flake check` 会报 "path does not exist"，
> 此时可临时改用 `nix flake check path:. --no-build` 或先 `git add`。

格式化（formatter 为 `nixfmt-tree`）：

```bash
nix fmt
```

> `nixfmt-tree` 会递归遍历仓库并格式化所有 `.nix` 文件，不再需要手动传文件列表。

## 远程桌面

远程桌面由 `wayvnc` 提供（VNC，端口 `5900`），随 niri 图形会话启动：

- 客户端连接 `<主机名或 IP>:5900`，用户名为 `visionary`，密码来自 sops 机密 `wayvnc-password`。
- 配置由 sops-nix 渲染到 `~/.config/wayvnc/config`；服务端使用 `--render-cursor`。
- 查看状态与日志：`systemctl --user status wayvnc`、`journalctl --user -u wayvnc -f`。

## 目录结构

```
├── flake.nix                    # 极简入口：inputs + nixConfig + mkFlake/import-tree
├── modules/                     # 全部 flake-parts 模块（import-tree 自动收集）
│   ├── flake/                   # flake 级输出：classes.nix（模块类声明）、checks.nix
│   ├── host/                    # nixosConfigurations.<hostname>
│   ├── nixos/                   # NixOS 类模块（default.nix 为启用清单）
│   │   └── optional/            # 默认不启用的 6 个模块（用 mkNixosModules 的函数参数开启）
│   ├── home/                    # Home Manager 类模块（default.nix 为启用清单）
│   └── devshells/               # 开发环境（flake.devShells，`nix develop` 进入）
├── host/identity.nix            # 主机名/架构/用户名/stateVersion/repoPath 的唯一来源（纯数据文件）
├── dotfile/                     # 用户原始配置；由 Home Manager 的 dotfile_dir 参数引用
├── packages/                    # 自定义包定义（callPackage 风格，default.nix 为注册表）
├── sops/                        # sops 密文（可安全入库）
└── AGENTS.md                    # 开发指南与易错点
```

### Flake 配置流向（Dendritic）

- `flake.nix` 只声明 inputs；`outputs` 一行调用 `flake-parts.lib.mkFlake`，并用 `inputs.import-tree ./modules` 递归加载全部模块——新增文件不需要改 flake.nix。
- 每个模块文件都是 flake-parts 模块，通过 `flake.modules.nixos.<name>` / `flake.modules.homeManager.<name>` 声明自己属于哪一类；class 选项在 `modules/flake/classes.nix` 中声明。同一个文件也可以同时提供多类模块。
- `modules/host/visionary-computer.nix` 组装唯一的 `nixosConfigurations.visionary-computer`，引用的模块清单来自 `self.modules.nixos.default`。
- `modules/nixos/default.nix` 是 NixOS 侧唯一启用清单；`modules/home/default.nix` 是 Home Manager 侧唯一启用清单。
- `packages/default.nix` 是自定义包注册表，`modules/flake/packages.nix` 派生出 `flake.overlays.default`（在 `modules/nixos/default.nix` 挂载）与 `flake.packages.<system>`。
- `identity` 不再通过 NixOS `specialArgs` 传递：系统模块在文件外层用 `let identity = import ../../host/identity.nix; in` 捕获；Home Manager 侧仍由 `modules/nixos/home-manager.nix` 的 `extraSpecialArgs` 注入 `inputs`/`identity`/`dotfile_dir`。

## 模块说明

### system（NixOS 侧）

> 下表文件均位于 `modules/nixos/`；`dms`/`flatpak`/`virtualization` 在 `modules/nixos/optional/`。

| 文件 | 说明 |
| --- | --- |
| `default.nix` | 系统模块聚合入口：集中导入启用中的模块 |
| `bootloader.nix` | systemd-boot、稳定分支最新内核 `linuxPackages_latest`（当前 7.3.x）、启动条目上限 8 |
| `nix.nix` | Nix 设置：实验特性、清华/ISCAS 镜像、GitHub token 引入、GOPROXY、store 自动优化 |
| `gc.nix` | 每周自动 GC（保留 14 天）与定期 store 优化 |
| `auto-upgrade.nix` | 每周自动升级：以 `identity.repoPath` 为 flake（可写仓库）更新 nixpkgs，只更新 `flake.lock`、不自动提交 |
| `fonts.nix` | Noto + Nerd Fonts 全家桶 |
| `networking.nix` | NetworkManager、防火墙放行 4096、5900 与 7600（TCP） |
| `open-ssh.nix` | OpenSSH，仅允许 visionary 用户 |
| `opengl.nix` | 图形栈与视频驱动包（Mesa、Intel VAAPI、NVIDIA VAAPI；本机使用 AMD 核显） |
| `audio.nix` | PipeWire + WirePlumber + 蓝牙音频工具 |
| `bluetooth.nix` | 蓝牙（关闭开机自启）、overskride |
| `fcitx5.nix` | fcitx5 输入法 + 中文字体优化 + 区域设置 |
| `gaming.nix` | Steam、Lutris、Gamescope、MangoHud |
| `hardware.nix` | 亮度、外设挂载、NTFS/exFAT、传感器工具 |
| `sddm.nix` | Qt6 SDDM + Candy 主题 + kwin 合成器 + Bibata 光标 |
| `niri.nix` | niri 本体 + xwayland-satellite（X11 应用兼容） |
| `shell.nix` | fish（默认 shell）+ 插件（fzf、hydro、forgit、grc） |
| `lsp.nix` | 全套语言服务器 |
| `dms.nix` | DankMaterialShell（默认禁用） |
| `flatpak-module.nix` | Flatpak + 国内镜像（默认禁用） |
| `virtualization.nix` | Docker + libvirt/QEMU 虚拟化（默认禁用） |
| `clash-verge.nix` | Clash Verge Rev（mihomo 内核，TUN 模式 + serviceMode + 自启动） |
| `deepseek-harness.nix` | 导入社区 flake `github:moraxyc/deepseek-harness.nix` 的 NixOS 模块：挂 `pkgs.dsh` overlay，并预留系统级 `programs.dsh`/`services.dsh` 选项（本机用 HM 侧的用户服务） |

### home（home-manager 侧）

> 下表文件均位于 `modules/home/`。

| 文件 | 说明 |
| --- | --- |
| `default.nix` | 用户级配置入口：设置用户信息并导入基础模块与程序集合 |
| `mutable.nix` | 自定义 `mutable` 选项：可写文件复制而非软链接 |
| `xdg.nix` | XDG 基目录与用户目录、Portal、mime 应用 |
| `qt.nix` | Qt5/Qt6 主题（qt5ct/qt6ct/Kvantum）、Colloid 图标、Nerd Fonts |
| `sops.nix` | Home Manager 侧 sops-nix 设置与密钥文件位置 |
| `git.nix` | Git 全局配置 |
| `bat.nix` | bat（带语法高亮的 cat） |
| `shell.nix` | starship 提示符、fish 配置（`rebuild` 命令） |
| `terminals.nix` | kitty 终端（含 wallbash 主题） |
| `dolphin.nix` | Dolphin + ark 压缩集成 + KDE 主题，目录默认打开器 |
| `yazi.nix` | yazi 终端文件管理器 + 预览依赖（PDF/视频/图片/压缩包） |
| `fastfetch.nix` | 系统信息展示（含 logo） |
| `chrome.nix` | chrome+ userChrome/user.js + 扩展 |
| `niri.nix` | niri 的 config.kdl（内联管理） |
| `neovim.nix` | Neovim + LazyVim：nix 锁 `lazy.nvim`/`LazyVim` 核心，其余插件由 lazy 首次启动克隆；Lua 配置镜像到 `~/.config/nvim` |
| `noctalia.nix` | Noctalia shell 全量配置 |
| `obsidian.nix` | 官方 AppImage 版 Obsidian：Wayland 启动、obsidian:// 协议、图标与桌面入口 |
| `ddns-go.nix` | ddns-go 用户级服务 + 配置（凭据经 sops-nix 模板注入） |
| `deepseek-harness.nix` | DeepSeek Harness（`dsh`）：社区 flake 的 HM 模块，声明式 `web` profile（bundles/patch）+ 用户级 `dsh-web` 服务（127.0.0.1:3080） |
| `opencode.nix` | opencode 配置（server/TUI 插件、AGENTS.md） |
| `nix-skills.nix` | 引入 `nix-skills` Home Manager 模块，把 Nix/NixOS 技能集安装到 `~/.config/opencode/skills` |
| `wayvnc.nix` | wayvnc VNC 用户服务与 sops 配置（绑定 niri 图形会话） |
| `frpc.nix` | frp 用户级客户端与 Web 管理面板 |

### devshells（开发环境）

| 文件 | 说明 |
| --- | --- |
| `cpp.nix` | 默认 C/C++ devShell：clang/clang++、clangd、clang-format、clang-tidy、cmake、ninja、gnumake、lldb；在仓库根目录 `nix develop` 进入 |

### packages（自定义包）

`packages/` 存放自定义包定义：每个文件是 `callPackage` 风格的包表达式，`packages/default.nix` 是名称注册表。`modules/flake/packages.nix` 从注册表派生两个输出：

- `flake.overlays.default`：由 `modules/nixos/default.nix` 通过 `nixpkgs.overlays` 只挂载一次，模块里直接用 `pkgs.<name>`（Home Manager 因 `useGlobalPkgs` 共用同一份 pkgs）；
- `flake.packages.<system>.<name>`：可单独构建调试，如 `nix build .#sddm-candy`。

不要再写相对路径的 `pkgs.callPackage ../../packages/xxx.nix {}`；新增包时在 `packages/` 加文件并在 `packages/default.nix` 登记名字即可。

| 文件 | 说明 |
| --- | --- |
| `sddm-candy.nix` | Candy 主题，已适配 Qt6（Qt5Compat.GraphicalEffects） |
| `obsidian-appimage.nix` | 官方 Obsidian AppImage：fetchurl 固定版本/sha256 + appimageTools 包装，强制 Wayland |
| `Bibata-Modern-Ice.nix` | 鼠标光标主题 |
| `fcitx5-pinyin-moegirl.nix` / `fcitx5-pinyin-zhwiki.nix` | fcitx5 中文词库 |
| `frpc-web.nix` | 固定上游 commit 构建 frpc-web，并适配用户级 systemd 与 `0.0.0.0` 监听 |

## Neovim C++ 开发环境

`nvim` 由 Home Manager 的 `programs.neovim` 提供，`defaultEditor = true` 让它成为 git 等外部工具的默认 `$EDITOR`。配置是 **LazyVim 发行版**，放在 `dotfile/.config/nvim/`，经软链接进入 `~/.config/nvim`，改完执行 `home-manager` 部署即生效。

- nix 只锁 `lazy.nvim` + `LazyVim` 两个核心（store 路径由 `modules/home/neovim.nix` 注入 `vim.g.nix_lazy_nvim` / `vim.g.nix_lazyvim`），框架本身可离线启动；
- LazyVim 默认插件族与 `lua/plugins/` 里的用户插件由 lazy.nvim 首次启动时从 GitHub 克隆到 `~/.local/share/nvim/lazy`，版本写入运行时生成的 `~/.config/nvim/lazy-lock.json`（建议提交以复现插件集合）；
- 配置布局：`lua/config/{lazy,options,keymaps,autocmds,clangd}.lua` + `lua/plugins/{clangd,dap,mason,treesitter}.lua`。

工程里的 clang/cmake/lldb 由 `nix develop` 提供（`modules/devshells/cpp.nix`）；nvim 自己用的 clangd/clang-format/lldb-dap 来自 `modules/home/neovim.nix` 的 `extraPackages`，不受 devShell 影响。Mason 的自动安装列表已清空（`lua/plugins/mason.lua`），外部工具一律由 nix 提供。

### 开始一个 CMake 工程

```bash
mkdir -p ~/code/demo/src && cd ~/code/demo
cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
nix develop        # 需要 clang/cmake/lldb 时先进入 devShell
nvim src/main.cpp
:ClangdSetDb       # 重新探测并重启 clangd（一般无需手动执行）
```

编译数据库生成后，clangd 才能正确解析宏、`include` 路径与 C++ 标准；没有时退回启发式模式，补全与重构质量明显下降。查找时每一级目录既看自身，也看 `build/`、`out/` 等常见构建子目录，因此 CMake 的 `build/compile_commands.json` 无需额外配置即可找到。打开 C/C++ 文件时按该文件重新定位，跨工程切换会自动刷新。

### 常用键位（`<leader>` 与 `<localleader>` 均为空格）

LazyVim 已提供大部分常用键位，下表只列本机常用的默认项与 `lua/config/keymaps.lua` 的覆盖项；完整列表见 `:Lazy keys`。

| 键位 | 功能 |
| --- | --- |
| `<leader>ff` / `<leader>sg` | 查找文件 / 工程内搜索（snacks.picker） |
| `<leader>e` / `<leader>bd` | 文件树 / 关闭当前缓冲区 |
| `<leader>uf` | 切换保存前自动格式化 |
| `<leader>tn/tc/tp/tnx/tm` | 标签页：新建 / 关闭 / 上一个 / 下一个 / 移动 |
| `<C-h/j/k/l>`、`<leader>wo/wv/ws/wq/w=` | 窗口跳转与分屏（`<leader>w` 为 `<C-w>` 前缀） |
| `<leader>y` / `<leader>p` | 复制到系统剪贴板 / 从系统剪贴板粘贴 |
| `\` | 清除搜索高亮 |
| `gd` / `gr` / `gI` / `K` | LSP：定义 / 引用 / 实现 / 悬浮文档 |
| `<leader>cr` / `<leader>ca` / `gl` | LSP：重命名 / 快速修复 / 行内诊断 |
| `]c` / `[c` | 在 Git hunk 之间跳转 |
| `<localleader>d` / `b` / `B` / `c` / `n` / `i` / `o` / `x` / `r` / `R` | 调试：dap-ui / 断点 / 当前行断点 / 继续 / 跳过 / 进入 / 跳出 / 结束 / 重启 / 选择目标 |
| `:Lazy` / `:Mason` / `:ClangdSetDb` | 插件管理 / Mason 面板 / 重新探测编译数据库并重启 clangd |

格式化在保存前由 LazyVim 的 conform.nvim 执行；没有配置 formatter 的语言回落到 LSP，C/C++ 即 clangd（等价 `clang-format`，共享项目的 `.clang-format`）。需要临时关闭自动格式化用 `<leader>uf`。

## 新增或修改模块

1. 在 `modules/nixos/` 或 `modules/home/` 新建 `.nix` 文件，并包装成 flake-parts 模块：
   ```nix
   { ... }:
   {
     flake.modules.nixos.<name> = { ... }: { /* 原模块内容 */ };
     # 或 flake.modules.homeManager.<name> = ...
   }
   ```
2. 启用模块：把 `<name>` 加进对应启用清单
   - 系统模块 → `modules/nixos/default.nix` 的 `imports`
   - 用户模块 → `modules/home/default.nix` 的 `imports`
3. 禁用模块：从启用清单里删掉该名字即可，文件保留。
4. 可选模块（`modules/nixos/optional/` 下的 dms/flatpak/gdm/nvidia/usb/virtualization）不放进 `imports`，而是用函数参数启用：
   ```nix
   modules = self.lib.mkNixosModules { optional = [ "dms" "nvidia" ]; };
   ```
   不传 `optional`（或传空列表）即全部关闭，见 `modules/host/visionary-computer.nix`。
5. 需要 flake input 或 identity 时，在模块文件**外层**捕获（`{ inputs, ... }:`，或 `let identity = import ../../host/identity.nix; in`），不要再新增 `specialArgs`。
6. 需要引用 `dotfile/` 下的文件时，在 Home Manager 模块中使用 `dotfile_dir`（由 `modules/nixos/home-manager.nix` 注入）：
   ```nix
   home.file.".config/xxx/yyy" = {
     source = dotfile_dir + /.config/xxx/yyy;
   };
   ```
7. 新增文件后先 `git add`：Git flake 源不包含未跟踪文件，否则 `nix flake check` 看不到新模块。

## 常用命令

```bash
# 部署（纯求值，无需 --impure）
sudo nixos-rebuild switch --flake .

# 进入 C/C++ 开发环境（clang/cmake/lldb 等，系统级不再安装）
nix develop

# 单独构建自定义包（packages/ 注册表）
nix build .#sddm-candy

# 查看系统代数并回滚
sudo nixos-rebuild list-generations
sudo nixos-rebuild switch --rollback

# GC
sudo nix-collect-garbage -d

# ddns-go 用户级服务日志
journalctl --user -u ddns-go -f

# opencode server（端口 4096，服务名 opencode2-serve）
journalctl --user -u opencode2-serve -f

# frpc 用户级服务日志
journalctl --user -u frpc -f

# frpc-web 管理面板日志
journalctl --user -u frpc-web -f
```

`frpc-web` 监听 `0.0.0.0:7600`，且 NixOS 防火墙对所有来源开放 TCP 7600；首次使用前，在 `~/.config/frpc-web.env` 中设置 `FRP_ADMIN_PASSWORD=<强密码>` 并将文件权限设为 `600`，然后 rebuild。该面板使用明文 HTTP，避免在不可信网络或公网暴露；面板写入的 frpc 配置保存在 `~/.local/state/frpc-web/frpc.toml`，不由 Nix 管理；UI 通过用户级 systemd 控制 `frpc.service`。Web 密码文件是此模块的本地明文例外，不会进入 Nix store。

`frpc.service` 已 `Install.WantedBy = [ "default.target" ]`，开机随用户 manager（`linger`）自启，并用 `Restart = always` 重试首次连接失败，不再需要登录面板手动重启。若经 frps 的 17600 端口（`frp` 代理 → 内网 `127.0.0.1:7600`）访问面板，面板发起的 restart/stop 会切断隧道本身、浏览器收不到响应；`packages/frpc-web.nix` 里的 `systemctl` 包装脚本因此把这两个子命令延迟 2 秒交给 `systemd-run --user --on-active=2` 执行，先让 HTTP 响应走完隧道再重启，面板即可正常显示结果。

## 注意事项

- **无需 `--impure`**：本机凭据由 sops-nix 在 activation 阶段解密注入（`sops.templates` + `sops.placeholder`），ddns-go/opencode 均已改为该方式，纯求值即可部署。纯模式下 flake 只读取 git 已跟踪的文件，新增文件请先 `git add`（或临时用 `path:.`）。
- **国内镜像（flake `nixConfig`）**：`flake.nix` 顶层的 `nixConfig.extra-substituters` 让系统 nix.conf 生效前也走清华/ISCAS 镜像。该设置不在 Nix 白名单内，需 `accept-flake-config` 才自动生效：`modules/nixos/nix.nix` 已设 `accept-flake-config = true`，但**首次** rebuild 时它尚未写入 `/etc/nix/nix.conf`，故首次请加 `--accept-flake-config`（或对交互提示回答 `y`）。
- **凭据保密**：所有密钥加密存于 `sops/secrets.yaml`（可安全入库），age 私钥在 `~/.config/sops/age/keys.txt`（严禁入库）。修改凭据后 `sops -e -i sops/secrets.yaml` 再 rebuild。
- **unstable 引用**：内核不再来自 unstable（改用稳定分支的 `linuxPackages_latest`）；仅少数包（如 clash-verge）从 `inputs.nixpkgs-unstable.legacyPackages.<system>` 取。opencode 2（V2 CLI，命令名 `opencode2`）来自 flake input `llm-agents`（`github:numtide/llm-agents.nix`），不加 `nixpkgs.follows`（见 AGENTS.md）。
- **`mutable` 文件**：`mutable = true` 的文件被复制而非软链接，且**必须同时 `force = true`**；从配置移除后目标文件不会自动删除。
- **DeepSeek Harness（`dsh`）用社区 flake**：`inputs.deepseek-harness`（`github:moraxyc/deepseek-harness.nix`，带 `inputs.nixpkgs.follows`）由 `modules/nixos/deepseek-harness.nix` 导入其 NixOS 模块（挂 `pkgs.dsh` overlay + 声明系统级 `programs.dsh`/`services.dsh`，默认关）；用户侧在 `modules/home/deepseek-harness.nix`：声明式 profile `web`（materializedName `nix-web`）+ 用户单元 `dsh-web`（`DSH_HOME=~/.dsh`，`127.0.0.1:3080`，随 linger 自启）。**装插件**＝往 `programs.dsh.profiles.web.bundles` 追加 `pkgs.dsh.bundles.<name>`（Nix 构建）或外部 spec `"@scope/pkg@1.2.3"`（launcher 启动时用 pnpm 装进 profile）。profile 默认 `mode = "managed"`：activation 与每次启动都会把 `package.json`/`cordis.patch.yml`/`pnpm-workspace.yaml` 恢复成 Nix 声明的内容，想用 Web UI 插件页／Config Editor 自由改就把该 profile 改成 `"mutable"`。裸 `dsh` 没有默认 profile（避免抢 dsh-web 的 3080），一次性任务用 `dsh --profile headless "…"`。该 flake 的 pnpm 依赖 FOD 里有 `cdn.sheetjs.com` 的 tarball（国内直连必 ECONNRESET），所以 `flake.nix` 的 `nixConfig` 与 `modules/nixos/nix.nix` 都加了 `deepseek-harness-nix.cachix.org`（含公钥）；**没有这个缓存会在 `dsh-workspace-pnpm-deps` 上构建失败**。API Key 在 Web UI 的 Settings → Models 配置，落地为 `~/.dsh/.credentials.yaml`（明文，禁止入库）。**当前 dsh 为 0.3.0-rc.2**，是 `modules/nixos/deepseek-harness.nix` 用 overlay 覆盖 `dshSources.dsh-workspace` 抬上去的（上游 main 已锁 0.3.0-rc.1，rc.2 的自动更新 PR #1070 未合并）；rc.2 与 rc.1 的 `pnpmDepsHash` 相同，rc.1 的 pnpm 依赖 FOD 已在 cachix，替代即可，不必再依赖 `cdn.sheetjs.com` 可达。上游合并后删掉覆盖与 `modules/nixos/deepseek-harness/` 目录，再 `nix flake update deepseek-harness`。
- **系统版本**：flake 跟随 `nixos-26.11`；`stateVersion` 保持 `26.05` 不变（它只用于状态迁移，不随发行版升级而改）。
- **linger**：用户级服务（ddns-go、opencode2-serve）开机自启依赖 `users.users.visionary.linger = true`。
- **VSCode 下载地址**：直接用 nixpkgs 自带的 `update.code.visualstudio.com`（`modules/nixos/default.nix` 只加 Wayland/IME 的 `commandLineArgs`）。曾硬编码的 `vscodeCdnUrl` 会随版本失效、导致 hash mismatch，已移除；若该域名再次被墙，用 `curl -I https://update.code.visualstudio.com/<版本>/linux-x64/stable` 的重定向地址再覆盖 `fetchurl`。
- **XWayland**：niri 25.08+ 无内嵌 XWayland，由 `xwayland-satellite` 提供，X11 应用依赖。
- **硬件配置**：`modules/nixos/hardware-configuration.nix` 由 `nixos-generate-config` 自动生成；当前手工将 `kvm-intel`/Intel 微码改为 AMD。重新生成会覆盖回 Intel 项，之后需再次改为 `kvm-amd`/AMD 微码。
- **Neovim 配置归属**：`~/.config/nvim` 由 `dotfile/.config/nvim` **逐文件建链**（目录本身可写，`lazy-lock.json` 等运行时文件直接落在里面），模块保持 `sideloadInitLua = true`，以免 home-manager 写入 `init.lua` 与目录镜像冲突。**不要给插件加 `config = ...`**。
- **Neovim 是 LazyVim 发行版**：nix 只锁 `lazy.nvim` + `LazyVim` 核心；其余插件（snacks、blink.cmp、nvim-treesitter 等）由 lazy.nvim 首次启动时联网克隆到 `~/.local/share/nvim/lazy`，版本记录在运行时生成的 `lazy-lock.json`（建议提交复现）。因此这些插件不在 nix store 里，升级用 `:Lazy update` 后提交 lockfile。
- **clangd 依赖编译数据库**：没有 `compile_commands.json` 时 clangd 退回启发式模式，头文件解析与重构会失效。CMake 工程用 `cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_EXPORT_COMPILE_COMMANDS=ON` 构建。查找逻辑在 `dotfile/.config/nvim/lua/config/clangd.lua` 的 `find_compile_commands`（`:ClangdSetDb` 定义在 `lua/config/autocmds.lua`）：每一级目录既看自身，也看 `build/`、`out/` 等常见构建子目录。重新生成数据库后用 `:ClangdSetDb` 刷新。
- **treesitter 语法**：parser 由 nvim-treesitter（LazyVim 默认插件族，main 分支）在首次打开对应文件时编译，依赖 PATH 上的 nix `tree-sitter` CLI 与 `gcc`（由 `modules/home/neovim.nix` 的 `extraPackages` 提供），产物落在 `~/.local/share/nvim/lazy/nvim-treesitter/parser/`。查询（queries）随插件自带；缺查询的症状是"不报错的纯文本"。
- **图标**：文件树、状态栏与补全菜单的图标由 LazyVim 默认图标插件提供，字形来自 Nerd Font（由 `modules/nixos/fonts.nix` 安装）。终端与 GUI 应用需选用对应 Nerd Font，否则图标位置显示为空白方块。

## 输入源

| 输入 | 来源 | 分支 |
| --- | --- | --- |
| nixpkgs | `github:nixos/nixpkgs` | `nixos-26.11` |
| nixpkgs-unstable | `github:NixOS/nixpkgs` | `nixos-unstable` |
| llm-agents | `github:numtide/llm-agents.nix` | — |
| deepseek-harness | `github:moraxyc/deepseek-harness.nix` | — |
| flake-parts | `github:hercules-ci/flake-parts` | — |
| import-tree | `github:vic/import-tree` | — |
| home-manager | `github:nix-community/home-manager` | `release-26.11` |
| nix-skills | `github:olafkfreund/nix-skills` | — |
| nixos-hardware | `github:NixOS/nixos-hardware` | `master` |
| noctalia | `github:noctalia-dev/noctalia-shell` | — |
| quickshell | `git+https://git.outfoxxed.me/quickshell/quickshell` | — |
| dms | `github:AvengeMedia/DankMaterialShell` | — |
| sops-nix | `git+https://gh-proxy.com/https://github.com/Mic92/sops-nix` | — |
