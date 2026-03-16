@echo off
setlocal EnableDelayedExpansion
chcp 950 >nul
::chcp 65001 >nul
echo ==========================================
echo      Python / Anaconda 全面掃描工具
echo ==========================================
echo.
set "JSON_FILENAME=%~dp0extra_packages.json"
call :ScanPython
if errorlevel 1 exit /b
call :JS_GUI_MENU
if errorlevel 1 exit /b
timeout /t 2
exit /b
:AddPython
:: ===============================
:: 子程序：加入 Python（去重 + 過濾 WindowsApps）
:: ===============================
(
    set "NEW=%~f1"
    :: 過濾 WindowsApps
    echo !NEW! | findstr /I "WindowsApps" >nul
    if !errorlevel! == 0 exit /b 0
    if not exist "!NEW!" exit /b 0
    :: 去重複
    for /L %%N in (1,1,!COUNT!) do (
        if /I "!PY[%%N]!"=="!NEW!" exit /b 1
    )
    :: 沒重複 → 加入陣列
    set /a COUNT+=1
    set "PY[!COUNT!]=!NEW!"
    exit /b 0
)
:ScanPython
:: ===============================
:: 子程序：掃描 Python
:: ===============================
(
    set COUNT=0
    :: 1. 掃描 PATH 內 python / py
    for /f "delims=" %%I in ('where python 2^>nul') do ( call :AddPython "%%I" )
    for /f "delims=" %%I in ('where py 2^>nul')     do ( call :AddPython "%%I" )
    :: 2. 掃描常見安裝位置
    for /d %%D in (
        "%LOCALAPPDATA%\Programs\Python\*"
        "%ProgramFiles%\Python*"
        "%USERPROFILE%\Anaconda*"
        "%USERPROFILE%\Miniconda*"
    ) do (
        if exist "%%D\python.exe" ( call :AddPython "%%D\python.exe" )
    )
    :: 3. 掃描 Conda 環境
    where conda >nul 2>nul
    if %errorlevel%==0 (
        echo 偵測到 conda，正在掃描環境...
        for /f "tokens=1,2*" %%A in ('conda env list ^| findstr /R "^[a-zA-Z]"') do (
            if exist "%%B\python.exe" ( call :AddPython "%%B\python.exe" )
        )
    )
    :: 4. 掃描專案內 venv
    for %%V in (.venv venv env) do (
        if exist "%%V\Scripts\python.exe" ( call :AddPython "%CD%\%%V\Scripts\python.exe" )
    )
)
echo.
echo ==========================================
echo 掃描完成，共找到 %COUNT% 個 Python
if !COUNT! EQU 0 (
    echo 沒有找到任何 Python 環境
    pause
    exit /b 1
) else (
    :: 列出清單
    set "LIST=%TEMP%\python_list.tmp"
    del "%LIST%" 2>nul
    :: - 動態加入掃描到的 Python 路徑
    set "JSON_CONTENT="
    for /L %%N in (1,1,!COUNT!) do (
        set "P=!PY[%%N]!"
        if exist "!P!" (
            :: 抓版本號
            set "VER="
            for /f "delims=" %%V in ('"!P!" -V 2^>nul') do ( set "VER=%%V" )
            :: 版本號欄位固定 15 字，右側補空格
            set "PAD=!VER!               "
            set "PAD=!PAD:~0,15!"
            echo %%N. !PAD! !P!
            :: 將選項寫入暫存檔，格式：索引|版本|路徑
            echo %%N^|!PAD!^|!P!>>"%LIST%"
            set "JSON_CONTENT=!JSON_CONTENT!,\"!P!\""
        )
    )
)
echo ==========================================
echo.
timeout /t 2
:JS_GUI_MENU
:: ===============================
:: 加入 JSON 更新程式碼
:: ===============================
:: PowerShell GUI 彈窗選擇 Python
:: ===============================
(
    :: - PY陣列 → 檢查存在 → 格式化版本 → ListBox + JSON累積
    ::   (1. 建立 Form  2. 建立 ListBox  3. 加入 Items  4. 建立 Button  5. ShowDialog)
    :: - 生成 PowerShell GUI 暫存檔 (TEMP_PS)
    :: - 執行 PowerShell → 選擇 Python → 回傳路徑
    :: - 生成 JSON 檔 (extra_packages.json)
    :: - 刪除 TEMP_PS
    :: - CMD 接收回傳值 → 顯示選擇或提示錯誤
)
set "TEMP_PS=%TEMP%\python_gui_menu.ps1"
:: - 用來顯示可選 Python 路徑
>> "%TEMP_PS%" (
    echo Add-Type -AssemblyName System.Windows.Forms
    echo Add-Type -AssemblyName System.Drawing
    echo.
    echo $Form               = New-Object System.Windows.Forms.Form
    echo $Form.Text          = "選擇 Python 環境"
    echo $Form.Size          = New-Object System.Drawing.Size^(600,300^)
    echo $Form.StartPosition = "CenterScreen"
    echo.
    echo $ListBox            = New-Object System.Windows.Forms.ListBox
    echo $ListBox.Size       = New-Object System.Drawing.Size^(550,200^)
    echo $ListBox.Location   = New-Object System.Drawing.Point^(20,20^)
    echo $ListBox.Font       = New-Object System.Drawing.Font^("Consolas",10^)
    echo.
)
timeout /t 5
:: - 分割暫存檔格式：索引|版本|路徑
>> "%TEMP_PS%" (
    echo $lines = Get-Content "$env:TEMP\python_list.tmp"
    echo.
    echo (
    echo    foreach ^($line in $lines^)
    echo    {
    echo        $parts   = $line -split '^|'
    echo        $index   = $parts[0]
    echo        $version = $parts[1]
    echo        $path    = $parts[2]
    echo        $obj     = [PSCustomObject]@{ Path= $path; Display= "$index. $version $path" }
    echo        $ListBox.Items.Add^($obj^) ^| Out-Null
    echo    }
    echo )
    echo.
)
timeout /t 3
:: - 按下確定，回傳選擇的 Python 路徑
:: - 最後 CMD 執行該檔並接收回傳值
>> "%TEMP_PS%" (
    echo $ListBox.DisplayMember = "Display"
    echo.
    echo $Button = New-Object System.Windows.Forms.Button
    echo $Button.Text = "確定"
    echo $Button.Location = New-Object System.Drawing.Point^(20,230^)
    echo.
    echo $Button.Add_Click^({ $Selected = $ListBox.SelectedItem; if ^($Selected -ne $null^) { Write-Output $Selected.Path; $Form.Close^(^) } else { [System.Windows.Forms.MessageBox]::Show^("請先選擇一個 Python"^) } })
    echo.
    echo $Form.Controls.Add($ListBox)
    echo $Form.Controls.Add($Button)
    echo $Form.Topmost = $true
    echo $Form.ShowDialog() ^| Out-Null
)
timeout /t 4
:: - 更新 JSON 的 Python.path，保留其他 Packages
set "JSON_FILE=%~dp0extra_packages.json"
set "JSON_CONTENT=!JSON_CONTENT:~1!"
>> "%TEMP_PS%" (
    echo.
    echo $jsonFile = "%JSON_FILE%"
    echo if ^(Test-Path $jsonFile^) {
    echo     $json = Get-Content $jsonFile ^| ConvertFrom-Json
    echo } else {
    echo     $json = @{Python=@{path=@()}}
    echo }
    echo $json.Python.path = @(!JSON_CONTENT!)
    echo $json ^| ConvertTo-Json -Depth 10 ^| Set-Content $jsonFile -Encoding UTF8
)
:: ====== 執行 PowerShell 並接收回傳值 ======
powershell -NoProfile -ExecutionPolicy Bypass -File "%TEMP_PS%"
echo JSON 已更新到 %JSON_FILE%
:: ====== 執行 PowerShell 並接收回傳值 ======
::for /f "delims=" %%R in ('powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%TEMP_PS%"') do (
::    set "SELECTED=%%R"
::)
::powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%TEMP_PS%"
del "%TEMP_PS%"
exit /b 0
::if not defined SELECTED (
::    echo 無效選擇
::    pause
::    exit /b 1
::) else (
::    echo.
::    echo 你選擇的是:
::    echo %SELECTED%
::    echo.
::    exit /b 0
::)
timeout /t 10