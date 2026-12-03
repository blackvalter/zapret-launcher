@echo off
setlocal EnableDelayedExpansion
set "ZAPRET_UI_FILE=%~f0"
set "LAUNCHER_VERSION=1.0.0"
set "LAUNCHER_REPO=blackvalter/zapret-launcher"
chcp 65001 >nul
(
    powershell -NoProfile -Command "$t=[IO.File]::ReadAllText($env:ZAPRET_UI_FILE); $p=[regex]::Match($t,'(?ms)^::UPDATER_BEGIN\r?$\n(.*?)^::UPDATER_END\r?$').Groups[1].Value; & ([scriptblock]::Create($p))"
    if errorlevel 42 if not errorlevel 43 "%~f0"
)
title Zapret
powershell -NoProfile -Command "$src=([IO.File]::ReadAllText($env:ZAPRET_UI_FILE) -split '(?m)^::FONT_SOURCE\r?$')[-1]; Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition $src; [void][ZapretFont]::Apply(); $w=[ZapretFont]::GetConsoleWindow(); if ([ZapretFont]::IsWindowVisible($w)) { [void][ZapretFont]::Center($w) }"
chcp 65001 >nul

:: --- НАСТРОЙКИ (ничего менять не нужно) ---
set "WORK_DIR=%SystemDrive%\zapret"
set "REPO=Flowseal/zapret-discord-youtube"
set "VER_FILE=%WORK_DIR%\version"
set "LAST_RUN_FILE=%WORK_DIR%\last_run.txt"
set "PS=powershell -NoProfile -ExecutionPolicy Bypass -Command"

:: --- нет zapret - качаем последнюю версию в C:\zapret ---
if not exist "%WORK_DIR%\bin\winws.exe" if not exist "%WORK_DIR%\bin\winws2.exe" (
    echo zapret не найден в %WORK_DIR% - скачиваю последнюю версию...
    call :DOWNLOAD
    if not exist "%WORK_DIR%\bin\winws.exe" if not exist "%WORK_DIR%\bin\winws2.exe" (
        echo ОШИБКА: не удалось скачать zapret. Проверь интернет и запусти снова.
        pause
        exit /b
    )
    for %%G in ("%~dp0" "%USERPROFILE%\Desktop\zapret-discord-youtube\") do (
        if not exist "%LAST_RUN_FILE%" if exist "%%~Glast_run.txt" copy /y "%%~Glast_run.txt" "%LAST_RUN_FILE%" >nul
    )
)
goto :MENU

:CHECK_UPDATES
echo [1/2] Проверка обновлений...
set "LATEST_VER="
for /f "usebackq delims=" %%a in (`%PS% "[Net.ServicePointManager]::SecurityProtocol='Tls12'; (Invoke-RestMethod 'https://api.github.com/repos/%REPO%/releases/latest' -TimeoutSec 10).tag_name.Trim()" 2^>nul`) do set "LATEST_VER=%%a"
set "CURRENT_VER=none"
if exist "%VER_FILE%" set /p CURRENT_VER=<"%VER_FILE%"
if not defined LATEST_VER (
    set "menuError=Не удалось проверить обновления: GitHub недоступен."
    goto :MENU
)
echo Текущая версия:  [%CURRENT_VER%]
echo Последняя версия: [%LATEST_VER%]
if "%CURRENT_VER%"=="%LATEST_VER%" (
    set "menuError=Установлена последняя версия."
    goto :MENU
)
echo.
echo Найдено обновление.
set "proceed="
set /p proceed="Обновить сейчас? (y/n): "
if /i not "%proceed%"=="y" goto :MENU
set "WAS_SERVICE="
sc query zapret >nul 2>&1 && set "WAS_SERVICE=1"
call :DOWNLOAD
if errorlevel 1 (
    pause
    goto :MENU
)
if defined WAS_SERVICE (
    set "LAST_FILE=general.bat"
    if exist "%LAST_RUN_FILE%" set /p LAST_FILE=<"%LAST_RUN_FILE%"
    call :INSTALL_SERVICE "!LAST_FILE!"
)

:MENU
set "INSTALLED="
set "RUNNING="
sc query zapret >nul 2>&1 && set "INSTALLED=1"
sc query zapret 2>nul | find "RUNNING" >nul && set "RUNNING=1"
set "autoStatus=выключен"
if defined INSTALLED set "autoStatus=неизвестно"
for /f "tokens=3" %%V in ('reg.exe query "HKLM\SYSTEM\CurrentControlSet\Services\zapret" /v Start 2^>nul ^| findstr /i "REG_DWORD"') do (
    if /i "%%V"=="0x2" set "autoStatus=включён"
    if /i "%%V"=="0x3" set "autoStatus=выключен"
    if /i "%%V"=="0x4" set "autoStatus=выключен"
)
set "LAST_FILE="
if exist "%LAST_RUN_FILE%" set /p LAST_FILE=<"%LAST_RUN_FILE%"
if not defined LAST_FILE set "LAST_FILE=general.bat"

set "lastLabel=!LAST_FILE!"
set /a count=0
for /f "delims=" %%F in ('powershell -NoProfile -Command "Get-ChildItem -LiteralPath $env:WORK_DIR -Filter 'general*.bat' -File | Sort-Object { if ($_.Name -eq 'general.bat') { '0' } else { '1'+[regex]::Replace(($_.BaseName -replace '[()]',''),'\d+',{param($m) $m.Value.PadLeft(10,'0')}) } } | ForEach-Object Name"') do (
    set /a count+=1
    set "file!count!=%%~nxF"
    set "label=%%~nF"
    if /i "!label!"=="general" (
        set "label=general"
    ) else if /i "!label:~0,9!"=="general (" (
        set "label=!label:~9,-1!"
    )
    if /i "%%~nxF"=="!LAST_FILE!" set "lastLabel=!label!"
    set "number= !count!"
    set "cell!count!=!number:~-2!. !label!"
)
set /a "rows=(count+1)/2"

:SHOW_MENU
set "winW=80"
set "winH=25"
for /f "tokens=1,2" %%W in ('powershell -NoProfile -Command "$w=$Host.UI.RawUI.WindowSize; if ($w.Width -gt 0) { Write-Output ('{0} {1}' -f $w.Width,$w.Height) }" 2^>nul') do (
    set "winW=%%W"
    set "winH=%%X"
)
set /a "span=winW-4,columns=2"
if !span! LSS 48 set /a columns=1
if !span! GEQ 75 if !winH! LSS 22 set /a columns=3
set /a "rows=(count+columns-1)/columns,colW=span/columns,half=span/2,free=winH-rows-10"
if defined menuError set /a free-=1
set "space= "
set "rule=─"
for /l %%B in (1,1,11) do (
    set "space=!space!!space!"
    set "rule=!rule!!rule!"
)
cls
set "status=служба не установлена"
if defined INSTALLED set "status=служба остановлена"
if defined RUNNING set "status=служба работает"
set "displayVersion="
for /f "tokens=2 delims==" %%V in ('findstr /i /c:"LOCAL_VERSION=" "%WORK_DIR%\service.bat" 2^>nul') do if not defined displayVersion set "displayVersion=%%V"
set "displayVersion=!displayVersion:"=!"
if not defined displayVersion if exist "%VER_FILE%" set /p "displayVersion="<"%VER_FILE%"
powershell -NoProfile -Command "try { $src=([IO.File]::ReadAllText($env:ZAPRET_UI_FILE) -split '(?m)^::FONT_SOURCE\r?$')[-1]; Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition $src -ErrorAction Stop; exit ([ZapretMenu]::Run()) } catch { exit 1 }"
set "uiResult=!errorlevel!"
if "!uiResult!"=="2000" exit /b 0
if "!uiResult!"=="2001" goto :CHECK_UPDATES
if "!uiResult!"=="2002" set "choice=s"
if "!uiResult!"=="2003" set "choice=d"
if !uiResult! GEQ 3001 set /a choice=uiResult-3000
if !uiResult! GEQ 2002 (
    set "menuError="
    goto :HANDLE_CHOICE
)
set "left=Zapret !displayVersion!!space!"
echo(  !left:~0,%half%!!status!
echo(  !rule:~0,%span%!
echo(
echo(  Стратегии    Автозапуск: !autoStatus!
if !count! EQU 0 echo Нет доступных стратегий
for /l %%N in (1,1,!rows!) do (
    set "row="
    for /l %%C in (1,1,!columns!) do (
        set /a "idx=%%N+(%%C-1)*rows"
        for %%I in (!idx!) do if %%I LEQ !count! (
            set "cell=!cell%%I!!space!"
            set "row=!row!!cell:~0,%colW%!"
        )
    )
    echo(  !row!
)
for /l %%B in (1,1,!free!) do echo(
echo(  !rule:~0,%span%!
if !count! GTR 0 echo(  [Enter] Запустить: !lastLabel!
set "left=[S] Запустить службу"
if defined RUNNING set "left=[S] Остановить службу"
set "left=!left!!space!"
if defined INSTALLED echo(  !left:~0,%half%![U] Проверить обновления
if not defined INSTALLED echo(  [U] Проверить обновления
set "left=[D] Убрать автозапуск!space!"
echo(  !left:~0,%half%![0] Выход
if defined menuError echo !menuError!
set "menuError="
set "choice="
set /p "choice=  Выбор: "
:HANDLE_CHOICE
if "!choice!"=="0" exit /b
if /i "!choice!"=="u" goto :CHECK_UPDATES
if /i "!choice!"=="s" (
    if defined RUNNING (
        call :STOP_ZAPRET
    ) else if defined INSTALLED (
        sc start zapret || pause
        timeout /t 2 /nobreak >nul
    )
    goto :MENU
)
if /i "!choice!"=="d" (
    call :REMOVE_SERVICE
    goto :MENU
)
if "!choice!"=="" if !count! GTR 0 (
    set "TARGET_BAT=!LAST_FILE!"
    goto :RUN
)
for /l %%N in (1,1,!count!) do if "!choice!"=="%%N" (
    set "TARGET_BAT=!file%%N!"
    goto :RUN
)
set "menuError=Неверный выбор."
goto :SHOW_MENU

:RUN
>"%LAST_RUN_FILE%" echo !TARGET_BAT!
call :INSTALL_SERVICE "!TARGET_BAT!"
if errorlevel 1 (
    pause
    goto :MENU
)
pause
exit /b


:: =========================================================================
:: Ставит стратегию службой Windows "zapret" (автозапуск при включении ПК).
:: Разбор строки winws взят дословно из service.bat Flowseal (Install Service).
:: =========================================================================
:INSTALL_SERVICE
set "selectedFile=%~1"
set "name=%~n1"
echo Ставлю "!name!" в автозапуск...
call :STOP_ZAPRET
sc delete zapret >nul 2>&1
pushd "%WORK_DIR%"
call service.bat load_game_filter
call service.bat load_user_lists
chcp 65001 >nul
if exist "%WORK_DIR%\bin\winws2.exe" goto :PARSE_WINWS2
set "EXE=winws.exe"
:: Args that should be followed by value
set "args_with_value=sni host altorder"

:: Parsing args (mergeargs: 2=start param|3=arg with value|1=params args|0=default)
set "args="
set "capture=0"
set "mergeargs=0"
set "BIN=%WORK_DIR%\bin\"
set "LISTS=%WORK_DIR%\lists\"
set QUOTE="

for /f "tokens=*" %%a in ('type "!selectedFile!"') do (
    set "line=%%a"
    call set "line=%%line:^!=EXCL_MARK%%"
    call set "line=!line!"

    echo !line! | findstr /i "winws.exe" >nul
    if not errorlevel 1 (
        set "capture=1"
    )

    if !capture!==1 (
        if not defined args (
            set "line=!line:*winws.exe"=!"
        )

        set "temp_args="
        for %%i in (!line!) do (
            set "arg=%%i"

            if not "!arg!"=="^" if not "!arg!"=="^^" (
                if "!arg:~0,2!" EQU "--" if not !mergeargs!==0 (
                    set "mergeargs=0"
                )

                if "!arg:~0,1!" EQU "!QUOTE!" (
                    set "arg=!arg:~1,-1!"

                    echo !arg! | findstr ":" >nul
                    if !errorlevel!==0 (
                        set "arg=\!QUOTE!!arg!\!QUOTE!"
                    ) else if "!arg:~0,1!"=="@" (
                        set "arg=\!QUOTE!@%WORK_DIR%\!arg:~1!\!QUOTE!"
                    ) else (
                        set "arg=\!QUOTE!%WORK_DIR%\!arg!\!QUOTE!"
                    )
                )

                if !mergeargs!==1 (
                    set "temp_args=!temp_args!,!arg!"
                ) else if !mergeargs!==3 (
                    set "temp_args=!temp_args!=!arg!"
                    set "mergeargs=1"
                ) else (
                    set "temp_args=!temp_args! !arg!"
                )

                if "!arg:~0,2!" EQU "--" (
                    set "mergeargs=2"
                ) else if !mergeargs! GEQ 1 (
                    if !mergeargs!==2 set "mergeargs=1"

                    for %%x in (!args_with_value!) do (
                        if /i "%%x"=="!arg!" (
                            set "mergeargs=3"
                        )
                    )
                )
            )
        )

        if not "!temp_args!"=="" (
            set "args=!args! !temp_args!"
        )
    )
)

:: Creating service with parsed args
netsh interface tcp set global timestamps=enabled >nul 2>&1

set ARGS=%args%
call set "ARGS=%%ARGS:EXCL_MARK=^!%%"

goto :CREATE_SERVICE

:PARSE_WINWS2
set "EXE=winws2.exe"
call service.bat load_youtube_ws
set "args=--chdir"
set "capture=0"
set QUOTE="

for /f "usebackq tokens=*" %%a in ("!selectedFile!") do (
    set "line=%%a"
    if !capture!==0 if /i "!line:~0,6!"=="start " (
        set "tail=!line:*winws2.exe"=!"
        if not "!tail!"=="!line!" (
            set "line=!tail!"
            set "capture=1"
        )
    )

    if !capture!==1 (
        if "!line:~-1!"=="^" (
            set "line=!line:~0,-1!"
        ) else (
            set "capture=2"
        )
        if "!line:~0,1!"==" " set "line=!line:~1!"
        if "!line:~-1!"==" " set "line=!line:~0,-1!"

        set "line=!line:%%BIN%%=.\!"
        set "line=!line:%%LISTS%%=..\lists\!"
        set "line=!line:%%LUA%%=..\lua\!"
        set "line=!line:%%GameFilter%%=%GameFilter%!"
        set "line=!line:%%GameFilterTCP%%=%GameFilterTCP%!"
        set "line=!line:%%GameFilterUDP%%=%GameFilterUDP%!"
        set "line=!line:%%YoutubeWSOptions%%=%YoutubeWSOptions%!"
        set "line=!line:%%YoutubeWSProfile%%=%YoutubeWSProfile%!"
        set "args=!args! !line!"
    )
)

if not !capture!==2 (
    echo ОШИБКА: в "!selectedFile!" не найдена команда запуска winws2.
    popd
    exit /b 1
)
set "ARGS=!args:%QUOTE%=\%QUOTE%!"

:CREATE_SERVICE
popd

sc create zapret binPath= "\"%WORK_DIR%\bin\!EXE!\" !ARGS!" DisplayName= "zapret" start= auto
sc description zapret "Zapret DPI bypass software" >nul
reg add "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube /t REG_SZ /d "!name!" /f >nul
sc start zapret >nul 2>&1
timeout /t 2 /nobreak >nul
sc query zapret | find "RUNNING" >nul
if errorlevel 1 (
    echo ОШИБКА: служба не запустилась - выбери другую стратегию.
    exit /b 1
)
echo Готово: "!name!" работает и сам запускается при включении ПК.
exit /b 0


:STOP_ZAPRET
net stop zapret >nul 2>&1
taskkill /IM winws.exe /IM winws2.exe /F >nul 2>&1
exit /b


:REMOVE_SERVICE
call :STOP_ZAPRET
sc delete zapret >nul 2>&1
net stop WinDivert >nul 2>&1
sc delete WinDivert >nul 2>&1
echo Автозапуск убран, zapret выключен.
exit /b


:: Качает последний релиз и раскладывает в C:\zapret (свои lists\*-user.txt не трогает)
:DOWNLOAD
set "UPD=%WORK_DIR%\_update"
if exist "%UPD%" rd /s /q "%UPD%"
mkdir "%UPD%" 2>nul
echo Загрузка...
%PS% "$ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol='Tls12'; $r=Invoke-RestMethod 'https://api.github.com/repos/%REPO%/releases/latest'; $a=@($r.assets | Where-Object { $_.name -like '*.zip' }); if ($a.Count) { $u=$a[0].browser_download_url } else { $u=$r.zipball_url }; Invoke-WebRequest -Uri $u -OutFile '%UPD%\z.zip' -UseBasicParsing; Expand-Archive -Path '%UPD%\z.zip' -DestinationPath '%UPD%\x' -Force; Set-Content -Path '%UPD%\ver.txt' -Value $r.tag_name"
set "SRC="
for /d %%d in ("%UPD%\x\*") do if exist "%%d\bin\winws.exe" set "SRC=%%d"
for /d %%d in ("%UPD%\x\*") do if exist "%%d\bin\winws2.exe" if exist "%%d\lua\zapret-lib.lua" set "SRC=%%d"
if not defined SRC (
    echo ОШИБКА загрузки. Проверь доступ к GitHub и содержимое архива.
    exit /b 1
)
call :STOP_ZAPRET
net stop WinDivert >nul 2>&1
robocopy "!SRC!" "%WORK_DIR%" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 exit /b 1
set "NEW_VER="
set /p NEW_VER=<"%UPD%\ver.txt"
>"%VER_FILE%" echo !NEW_VER!
rd /s /q "%UPD%"
echo zapret !NEW_VER! лежит в %WORK_DIR%
exit /b 0

::UPDATER_BEGIN
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo = $env:LAUNCHER_REPO
try {
    $release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -TimeoutSec 4
    $tag = [string]$release.tag_name
    if ($tag -notmatch '^v(\d+\.\d+\.\d+)$') { return }
    $version = $Matches[1]
    if ([version]$version -le [version]$env:LAUNCHER_VERSION) { return }
    $asset = @($release.assets | Where-Object name -eq '_ZAPRET.bat')
    if ($asset.Count -ne 1 -or $asset[0].digest -notmatch '^sha256:[0-9a-fA-F]{64}$') { return }
    $url = "https://github.com/$repo/releases/download/$tag/_ZAPRET.bat"
    if ($asset[0].browser_download_url -ne $url) { return }
} catch { return }
Write-Host "Доступно обновление меню: $env:LAUNCHER_VERSION -> $version"
if ((Read-Host 'Обновить сейчас? [Y/N]') -notin 'y','д') { return }
$dest = $env:ZAPRET_UI_FILE
$temp = Join-Path ([IO.Path]::GetDirectoryName($dest)) ([IO.Path]::GetRandomFileName())
try {
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $temp -TimeoutSec 30
    if ('sha256:'+(Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash -ne $asset[0].digest) { throw 'SHA-256 не совпадает' }
    $contents = [IO.File]::ReadAllText($temp)
    if (!$contents.Contains(('set "LAUNCHER_VERSION={0}"' -f $version))) { throw 'Версия файла не совпадает с релизом' }
    [IO.File]::Replace($temp,$dest,$dest+'.bak')
    exit 42
} catch {
    Write-Host "Не удалось обновить меню: $_"
    Start-Sleep -Seconds 2
} finally {
    if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
}
::UPDATER_END

::FONT_SOURCE
using System;
using System.Runtime.InteropServices;
public static class ZapretFont {
    [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
    public struct Font {
        public uint Size, Index;
        public short Width, Height;
        public int Family, Weight;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string Face;
    }
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int id);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern bool SetCurrentConsoleFontEx(IntPtr handle, bool maximum, ref Font font);
    [StructLayout(LayoutKind.Sequential)]
    struct Rect { public int Left, Top, Right, Bottom; }
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr hwnd);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
    static extern bool GetCurrentConsoleFontEx(IntPtr handle, bool maximum, ref Font font);
    public static SizeHint MeasureWindow(IntPtr hwnd, int count) {
        var font = new Font { Size=(uint)Marshal.SizeOf(typeof(Font)) };
        Rect outer;
        int cols=84, rows=22;
        if (GetWindowRect(hwnd,out outer) && GetCurrentConsoleFontEx(GetStdHandle(-11),false,ref font)
            && font.Width>0 && font.Height>0) {
            int frameW=Math.Max(0,outer.Right-outer.Left-Console.WindowWidth*font.Width);
            int frameH=Math.Max(0,outer.Bottom-outer.Top-Console.WindowHeight*font.Height);
            cols=(int)Math.Round((690.0-frameW)/font.Width);
            rows=(int)Math.Round((300.0-frameH)/font.Height);
        }
        return new SizeHint { Width=Math.Min(Console.LargestWindowWidth,Math.Max(48,cols)),
            Height=Math.Min(Console.LargestWindowHeight,Math.Max(15,rows+Math.Max(0,(count-23)/2))) };
    }
    public struct SizeHint { public int Width, Height; }
    public static bool Center(IntPtr hwnd) {
        Rect rect;
        if (hwnd == IntPtr.Zero || IsZoomed(hwnd) || !GetWindowRect(hwnd, out rect)) return false;
        var area = System.Windows.Forms.Screen.FromHandle(hwnd).WorkingArea;
        int x = area.Left + Math.Max(0, (area.Width - (rect.Right - rect.Left)) / 2);
        int y = area.Top + Math.Max(0, (area.Height - (rect.Bottom - rect.Top)) / 2);
        return SetWindowPos(hwnd, IntPtr.Zero, x, y, 0, 0, 0x0015);
    }
    public static bool Apply() {
        var font = new Font { Size=(uint)Marshal.SizeOf(typeof(Font)), Height=16, Family=54, Weight=400, Face="Consolas" };
        return SetCurrentConsoleFontEx(GetStdHandle(-11), false, ref font);
    }
}

public static class ZapretMenu {
    const ConsoleColor Accent = ConsoleColor.Cyan;
    static string Env(string key) { return Environment.GetEnvironmentVariable(key) ?? ""; }

    static void Paint(int x, int y, string text, int width, ConsoleColor ink, ConsoleColor paper) {
        if (width <= 0 || y >= Console.WindowHeight) return;
        Console.SetCursorPosition(Console.WindowLeft + x, Console.WindowTop + y);
        Console.ForegroundColor = ink;
        Console.BackgroundColor = paper;
        Console.Write(text.Length > width ? text.Substring(0, width) : text.PadRight(width));
    }

    public static int Run() {
        if (Console.IsInputRedirected || Console.IsOutputRedirected) return 1;
        int n = int.Parse(Env("count")), selected = 0;
        // Fit the initial window to two strategy columns and the command rows.
        // Leave subsequent manual resizes to the normal rendering loop.
        IntPtr window = ZapretFont.GetConsoleWindow();
        if (ZapretFont.IsWindowVisible(window)) {
            try {
                var size = ZapretFont.MeasureWindow(window,n);
                int width = size.Width;
                int height = size.Height;
                if (width > Console.BufferWidth || height > Console.BufferHeight)
                    Console.SetBufferSize(Math.Max(width, Console.BufferWidth), Math.Max(height, Console.BufferHeight));
                Console.SetWindowSize(width, height);
                ZapretFont.Center(window);
            } catch (System.IO.IOException) {
                // Console hosts that manage their own window retain their current size.
            } catch (ArgumentOutOfRangeException) { }
        }
        int minW=Console.WindowWidth,minH=Console.WindowHeight;
        for (int i = 0; i < n; i++)
            if (string.Equals(Env("file" + (i+1)), Env("LAST_FILE"), StringComparison.OrdinalIgnoreCase)) selected = i;
        var fg = Console.ForegroundColor;
        var bg = Console.BackgroundColor;
        bool cursor = Console.CursorVisible;
        int oldWidth = 0, oldHeight = 0, lastSelected = -1;
        string digits = "", notice = Env("menuError");
        bool installed = Env("INSTALLED") == "1", running = Env("RUNNING") == "1";
        try {
            Console.CursorVisible = false;
            while (true) {
                try {
                int w=Console.WindowWidth, h=Console.WindowHeight;
                int nw=Math.Max(w,Math.Min(minW,Console.LargestWindowWidth));
                int nh=Math.Max(h,Math.Min(minH,Console.LargestWindowHeight));
                if (ZapretFont.IsWindowVisible(window) && (nw>w || nh>h)) {
                    if(Console.BufferWidth<nw || Console.BufferHeight<nh)
                        Console.SetBufferSize(Math.Max(Console.BufferWidth,nw),Math.Max(Console.BufferHeight,nh));
                    Console.SetWindowSize(nw,nh);
                    oldWidth=0;
                    continue;
                }
                if(w<28 || h<10) {System.Threading.Thread.Sleep(60);continue;}
                int span=Math.Min(94,w-4), margin=(w-span)/2,cell=span/2;
                int rows=Math.Max(1,(n+1)/2),firstRow=4;
                int visible=Math.Max(1,Math.Min(rows,h-firstRow-5)),actionY=firstRow+visible+1;
                int offset = Math.Max(0, selected % rows - visible + 1);
                bool full = w != oldWidth || h != oldHeight || rows > visible;
                if (full || selected != lastSelected) {
                    if (full) {
                        Console.BackgroundColor = bg;
                        Console.Clear();
                        oldWidth=w; oldHeight=h;
                        Paint(margin,1,"Zapret "+Env("displayVersion"),cell-1,ConsoleColor.White,bg);
                        Paint(margin+cell,1,running ? "Служба работает" : installed ? "Служба остановлена" : "Служба не установлена",cell-1,running ? ConsoleColor.Green : ConsoleColor.Yellow,bg);
                        Paint(margin+cell,2,"Автозапуск: "+Env("autoStatus"),cell-1,ConsoleColor.Gray,bg);
                        Paint(margin,3,"Стратегии",cell-1,ConsoleColor.DarkGray,bg);
                        Paint(margin+cell,actionY,"[ Enter ] Запустить",cell-1,Accent,bg);
                        Paint(margin,actionY+1,"[ U ] Обновить",cell-1,ConsoleColor.Gray,bg);
                        if(installed) Paint(margin+cell,actionY+1,running ? "[ S ] Остановить" : "[ S ] Запустить",cell-1,ConsoleColor.Gray,bg);
                        if(installed) Paint(margin,actionY+2,"[ D ] Убрать автозапуск",cell-1,ConsoleColor.Gray,bg);
                        Paint(margin+cell,actionY+2,"[ Esc ] Выход",cell-1,ConsoleColor.Gray,bg);
                    }
                    for (int i=0; i<n; i++) {
                        int row=i%rows-offset;
                        if(row<0 || row>=visible || (!full && i!=selected && i!=lastSelected)) continue;
                        bool active=i==selected;
                        Paint(margin+(i/rows)*cell,firstRow+row,(active ? "> " : "  ")+Env("cell"+(i+1)),cell-1,active ? ConsoleColor.Black : ConsoleColor.Gray,active ? Accent : bg);
                    }
                    lastSelected=selected;
                }
                Paint(margin,actionY,notice.Length>0 ? notice : digits.Length>0 ? "Номер: "+digits : "[ ↑↓←→ ] Выбор / номер",cell-1,Accent,bg);
                while (!Console.KeyAvailable && w==Console.WindowWidth && h==Console.WindowHeight) System.Threading.Thread.Sleep(60);
                if (!Console.KeyAvailable) continue;
                var k=Console.ReadKey(true);
                int next=selected;
                notice="";
                if (k.Key==ConsoleKey.Escape || (k.KeyChar=='0' && digits.Length==0)) return 2000;
                if (k.Key==ConsoleKey.U) return 2001;
                if (installed && k.Key==ConsoleKey.S) return 2002;
                if (installed && k.Key==ConsoleKey.D) return 2003;
                if (n==0) continue;
                if (k.KeyChar>='0' && k.KeyChar<='9') {
                    string input=digits+k.KeyChar;
                    int num;
                    if(int.TryParse(input,out num) && num>=1 && num<=n) { digits=input; selected=num-1; }
                    else { digits=""; notice="Введите номер от 1 до "+n; }
                    continue;
                }
                if (k.Key==ConsoleKey.Backspace) { digits=""; continue; }
                digits="";
                if (k.Key==ConsoleKey.Enter) return 3001+selected;
                if (k.Key==ConsoleKey.UpArrow && selected%rows>0) next--;
                if (k.Key==ConsoleKey.DownArrow && selected%rows<rows-1 && selected+1<n) next++;
                if (k.Key==ConsoleKey.LeftArrow && selected>=rows) next-=rows;
                if (k.Key==ConsoleKey.RightArrow && (selected/rows+1)*rows<n) next=Math.Min(n-1,selected+rows);
                selected=next;
                } catch (ArgumentOutOfRangeException) { oldWidth=0; System.Threading.Thread.Sleep(50); }
                  catch (System.IO.IOException) { oldWidth=0; System.Threading.Thread.Sleep(50); }
            }
        } finally {
            Console.ForegroundColor=fg; Console.BackgroundColor=bg;
            Console.CursorVisible=cursor; Console.Clear();
        }
    }
}
