#!/usr/bin/env python3
"""Clash Verge / Mihomo 核心 API 命令行工具。

直接运行 `clashctl` 会进入交互式菜单，按数字选择操作；
也保留子命令形式，便于脚本调用。

默认 socket 为 $XDG_RUNTIME_DIR/clash-verge-rev/verge-mihomo.sock，
可用 CLASH_SOCKET 环境变量或 --socket 覆盖。
"""

from __future__ import annotations

import argparse
import concurrent.futures
import http.client
import json
import os
import socket
import subprocess
import sys
import unicodedata
import urllib.parse

GROUP_TYPES = {"Selector", "URLTest", "Fallback", "LoadBalance", "Relay"}
BUILTIN_TYPES = {"Direct", "Reject", "Pass", "Compatible", "PassRule", "RejectDrop"}
DEFAULT_URL = "https://www.google.com/generate_204"
DEFAULT_TIMEOUT = 5000
EXTERNAL_TARGETS = (
    ("https://www.google.com/generate_204", {204}),
    ("https://www.youtube.com", {200}),
    ("https://github.com", {200}),
)


def default_socket() -> str:
    override = os.environ.get("CLASH_SOCKET")
    if override:
        return override
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    return os.path.join(runtime, "clash-verge-rev", "verge-mihomo.sock")


class UnixHTTPConnection(http.client.HTTPConnection):
    def __init__(self, socket_path: str, timeout: float) -> None:
        super().__init__("localhost", timeout=timeout)
        self.socket_path = socket_path

    def connect(self) -> None:
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.settimeout(self.timeout)
        sock.connect(self.socket_path)
        self.sock = sock


def api(socket_path: str, method: str, path: str, payload=None, timeout: float = 10):
    conn = UnixHTTPConnection(socket_path, timeout)
    body = None
    headers = {}
    if payload is not None:
        body = json.dumps(payload).encode()
        headers["Content-Type"] = "application/json"
    try:
        conn.request(method, path, body=body, headers=headers)
        resp = conn.getresponse()
        raw = resp.read()
        if resp.status >= 400:
            message = raw.decode("utf-8", "replace").strip()
            raise RuntimeError(f"HTTP {resp.status}: {message}")
        if not raw:
            return None
        try:
            return json.loads(raw)
        except json.JSONDecodeError:
            return raw.decode("utf-8", "replace")
    finally:
        conn.close()


def fail(message: str) -> None:
    print(f"clashctl: {message}", file=sys.stderr)
    sys.exit(1)


def display_width(text: str) -> int:
    return sum(2 if unicodedata.east_asian_width(char) in "WF" else 1 for char in text)


def pad(text: str, width: int) -> str:
    return text + " " * max(0, width - display_width(text))


def fetch_proxies(socket_path: str) -> dict:
    data = api(socket_path, "GET", "/proxies")
    return data.get("proxies", {}) if isinstance(data, dict) else {}


def is_group(proxy: dict) -> bool:
    return proxy.get("type") in GROUP_TYPES or "all" in proxy


def is_builtin(proxy: dict) -> bool:
    return proxy.get("type") in BUILTIN_TYPES


def leaf_proxies(proxies: dict) -> dict:
    return {
        name: proxy
        for name, proxy in proxies.items()
        if not is_group(proxy) and not is_builtin(proxy)
    }


def selector_groups(proxies: dict) -> dict:
    return {
        name: proxy
        for name, proxy in proxies.items()
        if proxy.get("type") == "Selector"
    }


def preferred_group(proxies: dict) -> str | None:
    groups = selector_groups(proxies)
    for name in ("代理", "GLOBAL"):
        if name in groups:
            return name
    return next(iter(groups), None)


def quote(name: str) -> str:
    return urllib.parse.quote(name, safe="")


def delay_one(socket_path: str, name: str, url: str, timeout_ms: int):
    query = urllib.parse.urlencode({"url": url, "timeout": timeout_ms})
    try:
        result = api(
            socket_path,
            "GET",
            f"/proxies/{quote(name)}/delay?{query}",
            timeout=timeout_ms / 1000 + 3,
        )
    except Exception as exc:  # noqa: BLE001 - 单个节点失败不应中断整体测试
        return name, None, str(exc)
    if isinstance(result, dict) and "delay" in result:
        return name, result["delay"], None
    message = result.get("message") if isinstance(result, dict) else result
    return name, None, message or "失败"


def real_http_check(port: int, url: str, expected: set[int], timeout: int = 12):
    cmd = [
        "curl",
        "--noproxy",
        "",
        "-x",
        f"http://127.0.0.1:{port}",
        "-sS",
        "-L",
        "--max-redirs",
        "3",
        "-o",
        "/dev/null",
        "--connect-timeout",
        "5",
        "--max-time",
        str(timeout),
        "-w",
        "%{http_code} %{time_total}",
        url,
    ]
    try:
        result = subprocess.run(cmd, text=True, capture_output=True)
    except FileNotFoundError as exc:
        raise RuntimeError("找不到 curl，请确认包运行时包含 curl") from exc

    code, _, elapsed = result.stdout.strip().partition(" ")
    if result.returncode != 0:
        lines = result.stderr.strip().splitlines()
        message = lines[-1] if lines else f"curl exit {result.returncode}"
        return False, f"失败: {message}"
    if not code.isdigit() or int(code) not in expected:
        return False, f"HTTP {code or '?'} ({elapsed})"
    return True, f"HTTP {code} ({elapsed} s)"


def check_external(socket_path: str, node_name: str) -> None:
    port = core_mixed_port(socket_path)
    print(f"外网连通性（通过 127.0.0.1:{port}，当前代理 {node_name}）:")
    all_ok = True
    for url, expected in EXTERNAL_TARGETS:
        ok, detail = real_http_check(port, url, expected)
        all_ok = all_ok and ok
        print(f"  {pad(url, 46)} {detail}")
    print(f"  结论: {'可以访问外网' if all_ok else '外网访问失败'}")


def run_test(
    socket_path: str,
    url: str,
    timeout_ms: int,
    current: bool = False,
    group: str | None = None,
) -> None:
    proxies = fetch_proxies(socket_path)
    names: list[str]
    if current:
        target_group = group or preferred_group(proxies)
        if not target_group or target_group not in proxies:
            raise RuntimeError("找不到可用的 Selector 分组")
        node = proxies[target_group].get("now")
        if not node:
            raise RuntimeError(f"分组 {target_group} 没有当前节点")
        names = [node]
    elif group:
        data = proxies.get(group)
        if not data or "all" not in data:
            raise RuntimeError(f"分组不存在或不可选: {group}")
        names = [
            member
            for member in data["all"]
            if member in proxies
            and not is_group(proxies[member])
            and not is_builtin(proxies[member])
        ]
    else:
        names = sorted(leaf_proxies(proxies))

    if not names:
        raise RuntimeError("没有可测试的代理节点")

    results = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(8, len(names))) as pool:
        futures = [
            pool.submit(delay_one, socket_path, name, url, timeout_ms)
            for name in names
        ]
        for future in concurrent.futures.as_completed(futures):
            results.append(future.result())

    results.sort(key=lambda item: (item[1] is None, item[1] or 0, item[0]))
    print(f"测试目标: {url}  (超时 {timeout_ms} ms)")
    print(f"{pad('代理', 28)} {pad('类型', 12)} {pad('结果', 12)}")
    for name, delay, error in results:
        proxy_type = proxies.get(name, {}).get("type", "?")
        result = f"{delay} ms" if delay is not None else f"失败: {error}"
        print(f"{pad(name, 28)} {pad(proxy_type, 12)} {result}")

    if current:
        print()
        check_external(socket_path, names[0])


def print_status(socket_path: str) -> None:
    config = api(socket_path, "GET", "/configs")
    proxies = fetch_proxies(socket_path)
    tun = config.get("tun", {}) if isinstance(config, dict) else {}
    group = preferred_group(proxies)

    print(f"API:        {socket_path}")
    print(
        "核心:       "
        f"mode={config.get('mode', '?')}  mixed-port={config.get('mixed-port', '?')}"
    )
    print(
        "TUN:        "
        f"{'开启' if tun.get('enable') else '关闭'}"
        f"  device={tun.get('device', '?')}  stack={tun.get('stack', '?')}"
    )
    try:
        print_sysproxy_status()
    except (OSError, RuntimeError) as exc:
        print(f"系统代理:   无法读取（{exc}）")
    if group:
        current = proxies[group]
        history = current.get("history") or []
        delay = history[-1].get("delay") if history else None
        suffix = f"  最近延迟={delay} ms" if delay else ""
        print(f"{pad(group + ':', 12)}{current.get('now', '?')}{suffix}")


def print_list(socket_path: str) -> None:
    proxies = fetch_proxies(socket_path)
    groups = selector_groups(proxies)
    leaves = leaf_proxies(proxies)

    print("Selector 分组:")
    if not groups:
        print("  (无)")
    for name, group in groups.items():
        print(f"  {name}: {group.get('now', '?')}")
        for member in group.get("all", []):
            marker = "*" if member == group.get("now") else " "
            print(f"    {marker} {member}")

    print("\n节点:")
    if not leaves:
        print("  (无)")
    for name, proxy in sorted(leaves.items()):
        print(f"  {pad(name, 28)} {proxy.get('type', '?')}")


def select_proxy(socket_path: str, name: str, group: str | None = None) -> tuple[str, str]:
    proxies = fetch_proxies(socket_path)
    if name not in proxies:
        raise RuntimeError(f"代理不存在: {name}")

    if group:
        data = proxies.get(group)
        if not data or data.get("type") != "Selector":
            raise RuntimeError(f"{group} 不是可选的 Selector 分组")
        if name not in data.get("all", []):
            raise RuntimeError(f"{name} 不在分组 {group} 中")
        candidates = [group]
    else:
        candidates = [
            group_name
            for group_name, data in selector_groups(proxies).items()
            if name in data.get("all", [])
        ]

    if not candidates:
        raise RuntimeError(f"{name} 不在任何 Selector 分组中，请用 --group 指定")
    group_name = next(
        (preferred for preferred in ("代理", "GLOBAL") if preferred in candidates),
        candidates[0],
    )

    api(socket_path, "PUT", f"/proxies/{quote(group_name)}", {"name": name})
    after = fetch_proxies(socket_path).get(group_name, {})
    return group_name, after.get("now", name)


def set_tun(socket_path: str, enable: bool) -> bool:
    api(socket_path, "PATCH", "/configs", {"tun": {"enable": enable}})
    config = api(socket_path, "GET", "/configs")
    tun = config.get("tun", {}) if isinstance(config, dict) else {}
    return bool(tun.get("enable"))


def gsettings(*args: str) -> str:
    try:
        result = subprocess.run(
            ["gsettings", *args],
            check=True,
            text=True,
            capture_output=True,
        )
    except FileNotFoundError as exc:
        raise RuntimeError("找不到 gsettings，请确认包运行时包含 glib") from exc
    except subprocess.CalledProcessError as exc:
        message = (exc.stderr or exc.stdout or "").strip()
        raise RuntimeError(f"gsettings 执行失败: {message}") from exc
    return result.stdout.strip()


def unquote_setting(value: str) -> str:
    return value.strip("'")


def core_mixed_port(socket_path: str) -> int:
    config = api(socket_path, "GET", "/configs")
    port = config.get("mixed-port", 0) if isinstance(config, dict) else 0
    return int(port or 7897)


def print_sysproxy_status() -> None:
    mode = unquote_setting(gsettings("get", "org.gnome.system.proxy", "mode"))
    host = unquote_setting(gsettings("get", "org.gnome.system.proxy.http", "host"))
    port = gsettings("get", "org.gnome.system.proxy.http", "port")
    state = "开启" if mode == "manual" else "关闭"
    print(f"系统代理:   {state}  mode={mode}  http={host}:{port}")


def sysproxy_state() -> str:
    try:
        mode = unquote_setting(gsettings("get", "org.gnome.system.proxy", "mode"))
        return "开启" if mode == "manual" else "关闭"
    except (OSError, RuntimeError):
        return "未知"


def set_sysproxy(socket_path: str, enable: bool, port: int | None = None) -> None:
    if not enable:
        gsettings("set", "org.gnome.system.proxy", "mode", "none")
        return
    proxy_port = str(port or core_mixed_port(socket_path))
    gsettings("set", "org.gnome.system.proxy", "mode", "manual")
    for protocol in ("http", "https", "socks"):
        gsettings("set", f"org.gnome.system.proxy.{protocol}", "host", "127.0.0.1")
        gsettings("set", f"org.gnome.system.proxy.{protocol}", "port", proxy_port)


def apply_mode(socket_path: str, target: str, port: int | None = None) -> None:
    # 先开启目标接管方式，再关闭旧方式，避免命令失败时把网络留在无代理状态。
    if target == "tun":
        set_tun(socket_path, True)
        set_sysproxy(socket_path, False)
    elif target == "sysproxy":
        set_sysproxy(socket_path, True, port)
        set_tun(socket_path, False)
    else:
        set_sysproxy(socket_path, False)
        set_tun(socket_path, False)


def ask(prompt: str, choices: set[str]) -> str:
    while True:
        try:
            value = input(prompt).strip()
        except EOFError:
            return "0"
        if value in choices:
            return value
        print(f"无效输入，请输入: {' '.join(sorted(choices))}")


def pause() -> None:
    try:
        input("\n按回车返回菜单...")
    except EOFError:
        pass


def clear_screen() -> None:
    if sys.stdout.isatty():
        print("\033[2J\033[H", end="")


def menu_use(socket_path: str) -> None:
    proxies = fetch_proxies(socket_path)
    group = preferred_group(proxies)
    if not group:
        print("没有可用的 Selector 分组。")
        return

    data = proxies[group]
    members = [
        member
        for member in data.get("all", [])
        if member in proxies
        and not is_group(proxies[member])
        and not is_builtin(proxies[member])
    ]
    if not members:
        print(f"分组 {group} 里没有可切换的节点。")
        return

    current = data.get("now")
    print(f"\n分组: {group}    当前: {current}")
    for index, member in enumerate(members, 1):
        marker = "*" if member == current else " "
        print(f" {index:>2}) {marker} {member} ({proxies[member].get('type', '?')})")
    print("  0) 返回")

    choice = ask(" 请选择节点编号: ", {str(i) for i in range(len(members) + 1)})
    if choice == "0":
        return
    name = members[int(choice) - 1]
    selected_group, selected = select_proxy(socket_path, name, group)
    print(f"\n{selected_group} -> {selected}")


def menu_tun(socket_path: str) -> None:
    config = api(socket_path, "GET", "/configs")
    tun = config.get("tun", {}) if isinstance(config, dict) else {}
    print(f"\nTUN 当前: {'开启' if tun.get('enable') else '关闭'}")
    print(" 1) 开启")
    print(" 2) 关闭")
    print(" 0) 返回")
    choice = ask(" 请选择 [0-2]: ", {"0", "1", "2"})
    if choice == "0":
        return
    enabled = set_tun(socket_path, choice == "1")
    print(f"\nTUN 已{'开启' if enabled else '关闭'}")


def menu_sysproxy(socket_path: str) -> None:
    try:
        print_sysproxy_status()
    except (OSError, RuntimeError) as exc:
        print(f"系统代理状态读取失败: {exc}")
    print(" 1) 开启")
    print(" 2) 关闭")
    print(" 0) 返回")
    choice = ask(" 请选择 [0-2]: ", {"0", "1", "2"})
    if choice == "0":
        return
    set_sysproxy(socket_path, choice == "1")
    print()
    print_sysproxy_status()


def menu_mode(socket_path: str) -> None:
    print(" 1) TUN 模式（关闭系统代理）")
    print(" 2) 系统代理（关闭 TUN）")
    print(" 3) 全部关闭")
    print(" 0) 返回")
    choice = ask(" 请选择 [0-3]: ", {"0", "1", "2", "3"})
    if choice == "0":
        return
    target = {"1": "tun", "2": "sysproxy", "3": "off"}[choice]
    apply_mode(socket_path, target)
    print()
    print_status(socket_path)


def interactive_menu(socket_path: str) -> None:
    while True:
        clear_screen()
        try:
            config = api(socket_path, "GET", "/configs")
            proxies = fetch_proxies(socket_path)
        except (OSError, RuntimeError, http.client.HTTPException) as exc:
            print(f"无法连接 Clash 核心: {exc}")
            print("请确认 Clash Verge 正在运行。")
            try:
                answer = input("按回车重试，输入 q 退出: ").strip().lower()
            except EOFError:
                return
            if answer == "q":
                return
            continue

        tun = config.get("tun", {}) if isinstance(config, dict) else {}
        group = preferred_group(proxies)
        current = proxies.get(group, {}).get("now", "?") if group else "?"

        print("=" * 60)
        print(" Clash 控制台")
        print("=" * 60)
        print(
            f" 核心: mode={config.get('mode', '?')}  "
            f"mixed-port={config.get('mixed-port', '?')}"
        )
        print(
            f" TUN: {'开启' if tun.get('enable') else '关闭'}"
            f"    系统代理: {sysproxy_state()}"
        )
        print(f" 当前: {group or '-'} -> {current}")
        print("-" * 60)
        print(" 1) 查看详细状态")
        print(" 2) 测试所有节点延迟（www.google.com）")
        print(" 3) 测试当前节点（延迟 + 外网连通性）")
        print(" 4) 切换节点")
        print(" 5) 开关 TUN")
        print(" 6) 开关系统代理")
        print(" 7) 切换接管方式（TUN / 系统代理 / 关闭）")
        print(" 0) 退出")

        choice = ask(" 请选择 [0-7]: ", {str(i) for i in range(8)})
        if choice == "0":
            print("再见。")
            return

        try:
            if choice == "1":
                print()
                print_status(socket_path)
            elif choice == "2":
                print()
                run_test(socket_path, DEFAULT_URL, DEFAULT_TIMEOUT)
            elif choice == "3":
                print()
                run_test(socket_path, DEFAULT_URL, DEFAULT_TIMEOUT, current=True)
            elif choice == "4":
                menu_use(socket_path)
            elif choice == "5":
                menu_tun(socket_path)
            elif choice == "6":
                menu_sysproxy(socket_path)
            elif choice == "7":
                menu_mode(socket_path)
        except (OSError, RuntimeError, http.client.HTTPException) as exc:
            print(f"\n操作失败: {exc}")

        pause()


def cmd_status(args, socket_path: str) -> None:
    print_status(socket_path)


def cmd_list(args, socket_path: str) -> None:
    print_list(socket_path)


def cmd_test(args, socket_path: str) -> None:
    run_test(socket_path, args.url, args.timeout, args.current, args.group)


def cmd_use(args, socket_path: str) -> None:
    group, name = select_proxy(socket_path, args.name, args.group)
    print(f"{group} -> {name}")


def cmd_tun(args, socket_path: str) -> None:
    if args.action == "status":
        config = api(socket_path, "GET", "/configs")
        tun = config.get("tun", {}) if isinstance(config, dict) else {}
        print(
            f"TUN: {'开启' if tun.get('enable') else '关闭'}"
            f"  device={tun.get('device', '?')}  stack={tun.get('stack', '?')}"
        )
        return
    enabled = set_tun(socket_path, args.action == "on")
    print(f"TUN: {'开启' if enabled else '关闭'}")


def cmd_sysproxy(args, socket_path: str) -> None:
    if args.action == "status":
        print_sysproxy_status()
        return
    set_sysproxy(socket_path, args.action == "on", args.port)
    print_sysproxy_status()


def cmd_mode(args, socket_path: str) -> None:
    apply_mode(socket_path, args.target, args.port)
    print_status(socket_path)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="clashctl",
        description="通过 Clash 核心 API 测试/切换代理，并切换 TUN 或系统代理。",
        epilog=(
            "不带子命令运行 clashctl 会进入交互式数字菜单。"
            "注意：tun/sysproxy 直接操作 Clash 核心和 GNOME 代理设置，"
            "Clash Verge 面板里的开关状态不会同步。"
        ),
    )
    parser.add_argument(
        "-s",
        "--socket",
        help=f"Clash 核心 API Unix socket（默认 {default_socket()}）",
    )
    sub = parser.add_subparsers(dest="command", required=False)

    status = sub.add_parser("status", help="显示核心、TUN、系统代理和当前节点")
    status.set_defaults(func=cmd_status)

    list_cmd = sub.add_parser("list", help="列出 Selector 分组与节点")
    list_cmd.set_defaults(func=cmd_list)

    test = sub.add_parser("test", help="测试节点到目标 URL 的延迟")
    test.add_argument("--url", default=DEFAULT_URL, help=f"测试 URL（默认 {DEFAULT_URL}）")
    test.add_argument(
        "--timeout",
        type=int,
        default=DEFAULT_TIMEOUT,
        help=f"单节点超时毫秒数（默认 {DEFAULT_TIMEOUT}）",
    )
    test.add_argument("--current", action="store_true", help="只测试当前节点，并做真实外网 HTTP 检查")
    test.add_argument("--group", help="只测试指定分组的节点")
    test.set_defaults(func=cmd_test)

    use = sub.add_parser("use", help="切换 Selector 分组中的节点")
    use.add_argument("name", help="节点名称")
    use.add_argument("--group", help="显式指定分组（默认自动查找）")
    use.set_defaults(func=cmd_use)

    tun = sub.add_parser("tun", help="开关或查看 TUN")
    tun.add_argument("action", choices=["on", "off", "status"])
    tun.set_defaults(func=cmd_tun)

    sysproxy = sub.add_parser("sysproxy", help="开关或查看系统代理")
    sysproxy.add_argument("action", choices=["on", "off", "status"])
    sysproxy.add_argument("--port", type=int, help="代理端口（默认读取核心 mixed-port）")
    sysproxy.set_defaults(func=cmd_sysproxy)

    mode = sub.add_parser("mode", help="切换接管方式：TUN / 系统代理 / 全部关闭")
    mode.add_argument("target", choices=["tun", "sysproxy", "off"])
    mode.add_argument("--port", type=int, help="系统代理端口（默认读取核心 mixed-port）")
    mode.set_defaults(func=cmd_mode)

    return parser


def main() -> None:
    args = build_parser().parse_args()
    socket_path = args.socket or default_socket()
    if not os.path.exists(socket_path):
        fail(
            f"找不到 Clash 核心 socket: {socket_path}\n"
            "请确认 Clash Verge 正在运行，或用 CLASH_SOCKET/--socket 指定路径"
        )

    if not getattr(args, "command", None):
        try:
            interactive_menu(socket_path)
        except KeyboardInterrupt:
            print("\n已退出。")
        return

    try:
        args.func(args, socket_path)
    except (OSError, RuntimeError, http.client.HTTPException) as exc:
        fail(f"Clash API 调用失败: {exc}")


if __name__ == "__main__":
    main()
