@echo off
setlocal enabledelayedexpansion

rem 在 Windows 上调用 WSL 编译 UITapTweak（仅 rootless / iphoneos-arm64）
rem 产物出现在 ios-ui-auto\tweak\packages\ 下（WSL 通过 /mnt/c 写回 Windows）
rem
rem 用法：双击，或在 cmd 里执行 scripts\build-tweak-wsl.cmd

set "ROOT=%~dp0.."
for /f "delims=" %%i in ('wsl wslpath -a "%ROOT%"') do set "WSL_TWEAK=%%i\tweak"

echo [i] 目标：rootless (iphoneos-arm64)
echo [i] WSL 路径：%WSL_TWEAK%

wsl bash -lc "set -e; export THEOS=${THEOS:-$HOME/theos}; export PATH=$THEOS/bin:$PATH; cd '%WSL_TWEAK%' && sed -i 's/^Architecture: .*/Architecture: iphoneos-arm64/' control && make clean package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1"

if errorlevel 1 (
	echo.
	echo [x] 编译失败。常见原因：
	echo     1. 还没执行 wsl-setup-theos.sh
	echo     2. ~/.bashrc 里没有 export THEOS=$HOME/theos
	echo     3. 依赖缺失（重新跑一遍 wsl-setup-theos.sh）
	exit /b 1
)

echo.
echo [ok] 产物：
dir /b "%ROOT%\tweak\packages\*_iphoneos-arm64.deb"
echo.
echo 下一步：把 deb 传到手机用 Sileo 安装，或用 scripts\deploy-deb.sh 经 SSH 安装。
endlocal
