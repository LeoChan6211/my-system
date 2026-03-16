@echo off
chcp 950 >nul

echo ============================
echo Ubuntu-24.04 安裝至 D:\WSL\Ubuntu
echo ============================
echo.



:: ----------------------------
:: 1. 檢查是否為管理員
:: ----------------------------
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo 需要系統管理員權限，正在重新啟動...
    powershell -Command "Start-Process cmd -ArgumentList '/c %~s0' -Verb runAs"
    exit
)
echo 已取得系統管理員權限
echo.



:: ----------------------------
:: 2. 安裝 WSL
:: ----------------------------
wsl --status >nul 2>&1
if %errorlevel% neq 0 (
    echo 安裝 WSL...
    wsl --install --no-distribution
) else (
    echo 更新 WSL...
    wsl --update
)
echo.



:: ----------------------------
:: 3. 啟用 WSL 與虛擬機平台功能
:: ----------------------------
echo 啟用 WSL 與虛擬機平台功能...
:: 啟用 Windows 子系統 Linux 功能
dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart
:: 啟用虛擬機平台功能
dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart

echo 設定 WSL 預設版本為 2...
wsl --set-default-version 2
echo.



:: 提示第一次啟動
echo.
echo.
echo =========================================================
echo 注意：如果這是第一次啟動 Ubuntu-24.04
echo.
echo 如果出現初始化畫面或密碼設定，請完成操作
echo.
echo 若沒跑下去，按 Enter 繼續...
echo 直到出現 pause 代表完成
echo.
echo 請完成第一次初始化後：
echo 1. 在 Ubuntu 輸入 exit 退出
echo 2. 或重開本 BAT
echo.
echo 之後 BAT 才能繼續執行後續自動化命令
echo =========================================================
echo.
echo.



:: ----------------------------
:: 4. 安裝 Ubuntu-24.04
:: ----------------------------
echo 開始安裝 Ubuntu...
wsl -l -q | findstr /i "Ubuntu-24.04"
wsl --install -d Ubuntu-24.04
wsl -d Ubuntu-24.04 -u root -- bash -c "useradd -m myuser && echo 'myuser:password' | chpasswd"



:: ----------------------------
:: 5. 移動 Ubuntu 到 DIR
:: ----------------------------
:: 自動退出 shell
wsl -d Ubuntu-24.04 -e bash -c "exit"

:: 指定匯出路徑（請確認 D 碟存在且有足夠空間）
set DIR=D:\WSL\Ubuntu
mkdir %DIR% 2>nul
set "TAR_FILE=%DIR%\ubuntu.tar"

wsl --export Ubuntu-24.04 %TAR_FILE%
wsl --unregister Ubuntu-24.04
wsl --import Ubuntu-24.04 %DIR% %TAR_FILE%



:: ----------------------------
:: 6. 測試啟動 Ubuntu 一次後自動退出
:: ----------------------------
wsl -d Ubuntu-24.04 -- echo "Hello World from Ubuntu-24.04!"
:: wsl -d Ubuntu-24.04 -- true
wsl --shutdown
echo.


:: ----------------------------
:: 7. 查看結果
:: ----------------------------
:: 查看目前 WSL 安裝
echo ==============================
echo   WSL Installed Distros
echo ==============================
wsl -l -v
echo.
:: 查看 WSL 版本
echo ==============================
echo   WSL Status
echo ==============================
wsl --status
echo.



set "ISO_PS=%DIR%\DownloadUbuntuISO.ps1"

:: ----------------------------
:: 8. 下載 Ubuntu 24.04 Desktop ISO
:: ----------------------------
(
    echo [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    echo # 建立 isoFolder
    echo $isoFolder = "%DIR%"
    echo if ^(!^(Test-Path $isoFolder^)^) ^{ New-Item -ItemType Directory -Path $isoFolder ^}

    echo # 開始下載
    echo $isoURL = "https://releases.ubuntu.com/24.04/ubuntu-24.04.4-live-server-amd64.iso"
    echo $isoFile = "$($isoFolder)\ubuntu.iso"
    echo # 如果 PowerShell 版本老，可以加上 -UseBasicParsing
    echo try ^{
    echo     Invoke-WebRequest -Uri $isoURL -OutFile $isoFile -UserAgent "Mozilla/5.0" -UseBasicParsing
    echo ^} catch ^{
    echo     Write-Host "ISO 下載 URL 錯誤或無法存取，請檢查網路或網址"
    echo     exit 1
    echo ^}
) > %ISO_PS%

powershell -ExecutionPolicy Bypass -File "%ISO_PS%"
echo ISO下載完成
echo.



:: ----------------------------
:: 9. 建立桌面捷徑
:: ----------------------------
(
    echo $desktop = [Environment]::GetFolderPath^("Desktop"^)
    echo $WshShell = New-Object -ComObject WScript.Shell

    echo $s = $WshShell.CreateShortcut^("$desktop\Ubuntu.lnk"^)
    echo $s.TargetPath = "wsl.exe"
    echo $s.Arguments = "-d Ubuntu-24.04"
    echo $s.IconLocation = "C:\Windows\System32\wsl.exe"
    echo $s.Save^(^)
) > "%ISO_PS%"

powershell -ExecutionPolicy Bypass -File "%ISO_PS%"
echo 建立桌面捷徑完成
echo.
del %ISO_PS%


:: ----------------------------
:: 10. 建立 Linux 使用者並設為預設
:: ----------------------------
:: 將 Ubuntu 使用者設為 %WINUSER%
set "WINUSER=%USERNAME%"
set LINUXUSER=user
echo 設定 root 自動登入...

:: 建立使用者並加到 sudo 群組，如果已存在則跳過
set CMD1=id -u %LINUXUSER% ^> /dev/null 2^>^&1 ^|^| (useradd -m -s /bin/bash %LINUXUSER% ^&^& usermod -aG sudo %LINUXUSER%)
wsl -d Ubuntu-24.04 -u root -- bash -c "%CMD1%"
:: 設定預設登入使用者
set CMD2=printf '[user]\ndefault=%LINUXUSER%\n' ^> /etc/wsl.conf
wsl -d Ubuntu-24.04 -u root -- bash -c "%CMD2%"

echo 完成！預設使用者已設為 %WINUSER%
echo.

echo pause
pause



:: ----------------------------
:: @ 刪除
:: ----------------------------

:: 移除 Ubuntu
:: wsl --unregister Ubuntu-24.04

:: 移除 WSL
:: wsl --uninstall

:: 刪除 WSL 路徑
:: rmdir /s /q D:\WSL