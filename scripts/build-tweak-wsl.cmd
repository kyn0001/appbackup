@echo off
setlocal enabledelayedexpansion

rem 在 Windows 上调用 WSL 编译 UITapTweak，产物直接出现在
rem ios-ui-auto\tweak\packages\ 下（WSL 通过 /mnt/c 写回 Windows）
rem
rem 用法：
rem   build-tweak-wsl.cmd            编译 rootful（多数越狱）
rem   build-tweak-wsl.cmd rootless  编译 rootless（Dopamine / palera1n rootless）

set "ROOT=%~dp0.."
for /f "delims=" %%i in ('wsl wslpath -a "%ROOT%"') do set "WSL_TWEAK=%%i\tweak"

if /i "%1"=="rootless" (
	set "SCHEME=THEOS_PACKAGE_SCHEME=rootless"
	echo [i] 目标：rootless
) else (
	set "SCHEME="
	echo [i] 目标：rootful
)

echo [i] WSL 路径：%WSL_TWEAK%

wsl bash -lc "set -e; export THEOS=${THEOS:-$HOME/theos}; export PATH=$THEOS/bin:$PATH; cd '%WSL_TWEAK%' && %SCHEME% make package FINALPACKAGE=1"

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
dir /b "%ROOT%\tweak\packages\*.deb"
echo.
echo 下一步：把 deb 传到手机用 Sileo 安装，或用 scripts\deploy-deb.sh 经 SSH 安装。
endlocal
