# DeepSeek Harness（命令 `dsh`）—— DeepSeek 官方开源的 AI agent harness，
# 「一切皆插件」：模型适配器、工具、会话、agent loop 都是 Cordis 插件。
# 打包与集成来自社区 flake github:moraxyc/deepseek-harness.nix（nixpkgs 26.11 自带的
# deepseek-harness 只有 0.2.2-rc.3，且没有服务与声明式 profile）；overlay 在
# modules/nixos/deepseek-harness.nix 注入，见 flake.nix 的 inputs。
#
# 数据目录（DSH_HOME，默认 ~/.dsh）由 CLI 与用户服务共用：
#   ~/.dsh/profiles/nix-web/{package.json,cordis.patch.yml,pnpm-workspace.yaml}
#     profile 清单（组合包顺序 + 插件依赖）、profile 级 patch、pnpm 工作区设置
#   ~/.dsh/cordis.patch.yml   home 级 patch（对所有 profile 生效，优先级最高）
#   ~/.dsh/.credentials.yaml  模型 API Key（运行时写入，明文，禁止入库）
# 层叠顺序：base 层 → bundles（按列表顺序，后者覆盖前者）→ profile patch → home patch。
#
# 声明式边界：profile 默认 `mode = "managed"`，activation 与每次 `dsh` 启动都会把
# package.json / cordis.patch.yml / pnpm-workspace.yaml 恢复成 Nix 声明的内容；
# 想改用 Web UI 的插件页 / Config Editor 自由编辑，把该 profile 的 mode 改成
# `"mutable"`（只在目录不存在时播种一次，之后 Nix 不再接管）。改 managed profile
# 的目录名/模式前先读上游迁移说明，否则可能触发「拒绝接管已有未纳管 profile」。
{ inputs, ... }:
{
  flake.modules.homeManager.deepseek-harness =
    { config, pkgs, ... }:
    let
      dsh = config.programs.dsh;
    in
    {
      imports = [ inputs.deepseek-harness.homeModules.default ];

      programs.dsh = {
        enable = true;

        # 唯一受 Nix 管理的 profile：`web`（materializedName = `nix-web`）。
        # 后续装插件就往 bundles 里追加——两种写法可以混用：
        #   pkgs.dsh.bundles.xxx        Nix 构建的 bundle（进 nix store，可离线）
        #   "@scope/dsh-plugin@1.2.3"   外部 npm 包（launcher 首次启动时用 pnpm 装进
        #                               profile 的 node_modules；想跳过安装设
        #                               DSH_NIX_EXTERNAL_INSTALL=0）
        # 这里显式列出 web-app，与上游 presets.web 等价，作为加插件的基础。
        # 登录闸门用 dsh-webui-oauth（Yuuz12/dsh-webui-auth 的增强替代版）：
        # deny-by-default 包住 /api 与 /plugins，未登录的浏览器只能看到登录页，
        # 拿不到任何接口/实时连接；账号密码在首次访问 /dsh-webui-oauth/login
        # 时用 setup-token 创建（token 在 profile 的 .dsh-webui-auth/setup-token）。
        # 注意：**不要**同时装原版 dsh-webui-auth——两者抢同一批路由，新版会
        # 直接拒绝启动（原版在 0.3.0 上还会把 `/` 变 404，已弃用）。
        profiles.web = {
          bundles = [
            pkgs.dsh.bundles.web-app
            "dsh-webui-oauth@0.9.7"
          ];

          # profile 级 patch：`id` 定位条目（替换整个 config / 禁用），或用
          # `insert:` 插入新条目。例（改默认模型）：
          #   {
          #     id = "agent-default-model";
          #     config = {
          #       provider = "deepseek-official";
          #       model = "deepseek-flash";
          #     };
          #   }
          # 也可直接写 YAML 字符串（支持 `!!js` 表达式）。
          patch = [ ];

          # mode = "managed";  # 默认；改 "mutable" 则把 profile 交给 dsh 自己管
          #
          # 本机用 mutable：manage 模式会在**每次启动/激活**把 package.json、
          # cordis.patch.yml、pnpm-workspace.yaml 恢复成 Nix 声明的内容，于是
          # Web UI 里装的插件（写 package.json）和模型设置（写
          # cordis.patch.yml）一重启就没了。mutable 只在目录不存在时播种一次，
          # 之后完全由 dsh/Web UI 维护。
          # 代价：Nix 里改 bundles 不会自动同步到已有 profile；需要重置时手动
          #   rm -rf ~/.dsh/profiles/nix-web && systemctl --user restart dsh-web
          mode = "mutable";
        };

        # 不带 `--profile` 时的默认 profile：保持 null，避免裸 `dsh` 去抢
        # dsh-web 服务已占用的 3080 端口。一次性任务用 `dsh --profile headless "…"`。
        defaultProfile = null;

        # home 级 patch（~/.dsh/cordis.patch.yml），作用于所有 profile。
        # null = 不管理该文件，交给 dsh 自己写。
        patch = null;
      };

      # 用户级 Web 服务：单元 `dsh-web`，`DSH_HOME=~/.dsh`（与 CLI 共用会话/凭据），
      # 只监听 `127.0.0.1:3080`，随 default.target 自启（依赖系统侧 linger，
      # 见 modules/nixos/default.nix）。远程访问走 frp 隧道：dsh 的 `/api` 与
      # WebSocket 有浏览器信任栅栏，非回环 Host 必须列进 `trustedHosts`，否则
      # 一律 403（实测：Host=h.k.tangbk.top 不加就 403，加上后变成 401=只差认证）。
      # 排查：systemctl --user status dsh-web / journalctl --user -u dsh-web -f
      services.dsh = {
        enable = true;
        profile = dsh.profiles.web.materializedName;
        port = 3080;

        # 外网域名（经 frp 暴露，TLS 由 dsh 自己终结）。`--trusted-host` 同时
        # 喂给 client-connection.trustedHosts，HTTP API 与 WS 共用。
        trustedHosts = [ "hk.tangbk.top" ];

        # `--public-url` 只影响打印/打开的 URL 与 DSH_WEB_URL（不授予信任）。
        # 证书来自 HK 上那份，拷到本机 ~/.config/dsh-tls/certs/（权限 600，绝不入库）：
        # dsh 自己说 HTTPS 后 cookie 带 Secure、authority 与 Origin 都是 https，
        # HK 上不用装反代，frp 只做裸 TCP 转发（remotePort=443 → localPort=3080）。
        # 续期：HK 上换证后重拷这两份并 `systemctl --user restart dsh-web`
        # （当前证书 notAfter=2027-02-05，ZeroSSL ECC）。
        # 注意：文件缺失时 dsh 起不来，dsh-web 会按 RestartSec 反复重试。
        extraArguments = [
          "--public-url"
          "https://hk.tangbk.top:13080"
          "--tls-cert"
          "${config.home.homeDirectory}/.config/dsh-tls/certs/fullchain.pem"
          "--tls-key"
          "${config.home.homeDirectory}/.config/dsh-tls/certs/privkey.pem"
        ];

        # 需要密钥类环境变量时（可指向 sops-nix 渲染的文件）：
        # environmentFile = "/run/secrets/dsh.env";   # 内含 DEEPSEEK_API_KEY=…
      };

      # dsh-whale-widget 的浏览器信任（frp 反代场景必需）：当前 dsh 没有
      # connection.requestRejection 栅栏，插件的回环/同源校验会把非回环 Host
      # 一律 403。条目带端口匹配整条 authority（hk.tangbk.top:13080），
      # 不带端口匹配 hostname。写接口另需 DSHW_ADMIN_HOSTS（默认空 = 只允许本机写）。
      #
      # 用 systemd drop-in 而不是 unit 选项：插件换版本、宿主加/减栅栏都不用动
      # 服务定义；生效需 `systemctl --user daemon-reload && systemctl --user
      # restart dsh-web`（home-manager switch 只换文件，不重载用户单元）。
      xdg.configFile."systemd/user/dsh-web.service.d/10-dshw-trusted-hosts.conf".text = ''
        [Service]
        Environment="DSHW_TRUSTED_HOSTS=hk.tangbk.top:13080,hk.tangbk.top"
        Environment="DSHW_ADMIN_HOSTS=hk.tangbk.top:13080,hk.tangbk.top"
      '';
    };
  }
