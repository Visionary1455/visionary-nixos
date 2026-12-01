# C/C++ 开发环境（devShell）
# 工具链从系统级移到这里，按需进入：在仓库根目录执行 `nix develop`。
# 注意：clangd 需要与 clang 同版本的运行时，因此整组工具统一取自 nixpkgs 的 LLVM。
{ inputs, ... }:
let
  identity = import ../../host/identity.nix;
  pkgs = inputs.nixpkgs.legacyPackages.${identity.system};
in
{
  flake.devShells.${identity.system}.default = pkgs.mkShell {
    name = "visionary-cpp";

    packages = with pkgs; [
      # 编译器：clang / clang++（clang-tools 不含编译器本体，需单独声明）
      clang

      # LLVM 工具链：clangd（LSP）/ clang-format / clang-tidy
      clang-tools

      # 构建工具：CMake 配合 Ninja 生成 compile_commands.json，clangd 依赖它获取
      # 真实的宏定义、include 路径与 C++ 标准；gnumake 用于传统 Makefile 工程
      cmake
      ninja
      gnumake

      # LLDB 调试器：其自带的 lldb-dap 是 nvim-dap 的 C/C++ 调试适配器（见 modules/home/neovim.nix）
      lldb
    ];

    shellHook = ''
      echo "C/C++ 开发环境：cmake -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
      echo "（nvim 内的 clangd/lldb-dap 由 modules/home/neovim.nix 的 extraPackages 提供，不依赖本 shell）"
    '';
  };
}
