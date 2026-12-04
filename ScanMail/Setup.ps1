# Setup.ps1 — установщик ScanMail для Windows 10/11 (Windows PowerShell 5.1).
# Работает без сторонних программ. Параметры можно передавать через Setup.cmd.
param(
    [string]$SourceDir = '',
    [string]$InstallDir = '',
    [string]$WatchDir = '',
    [switch]$Autostart,
    [switch]$Silent,
    [switch]$Uninstall,
    [switch]$NoShortcuts
)
$ErrorActionPreference = 'Stop'

if (-not $SourceDir) { $SourceDir = $PSScriptRoot }
if (-not $InstallDir) { $InstallDir = 'C:\ScanMail' }
if (-not $WatchDir) { $WatchDir = 'C:\ScanSend' }

$InstallDir = $InstallDir.TrimEnd('\')
$WatchDir = $WatchDir.TrimEnd('\')
$files = @('ScanMail.ps1', 'Запустить.cmd', 'ИНСТРУКЦИЯ.txt', 'Setup.ps1')
$regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ScanMail'

function Write-Info($text) { Write-Host $text }
function Ask-YesNo($question, $default) {
    if ($Silent) { return $default }
    $suffix = if ($default) { ' (Y/n)' } else { ' (y/N)' }
    $answer = Read-Host ($question + $suffix)
    if ([string]::IsNullOrWhiteSpace($answer)) { return $default }
    return ($answer.Trim().ToLower() -in @('y', 'yes', 'д', 'да'))
}

function Get-DesktopDir { [Environment]::GetFolderPath('Desktop') }
function Get-StartMenuDir { [Environment]::GetFolderPath('StartMenu') }
function Get-StartupDir { Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup' }

function New-Shortcut($path, $target, $arguments, $workDir, $description) {
    $sh = New-Object -ComObject WScript.Shell
    $sc = $sh.CreateShortcut($path)
    $sc.TargetPath = $target
    $sc.Arguments = $arguments
    $sc.WorkingDirectory = $workDir
    $sc.Description = $description
    $sc.Save()
}
function Remove-Shortcut($path) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force } }

function Install-ScanMail {
    if (-not (Test-Path -LiteralPath (Join-Path $SourceDir 'ScanMail.ps1') -PathType Leaf)) {
        throw "В папке $SourceDir нет файла ScanMail.ps1. Распакуйте все файлы установки рядом с Setup.ps1."
    }
    if (-not (Test-Path -LiteralPath $InstallDir -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    }
    foreach ($f in $files) {
        $src = Join-Path $SourceDir $f
        $dst = Join-Path $InstallDir $f
        if (Test-Path -LiteralPath $src -PathType Leaf) {
            if ([IO.Path]::GetFullPath($src) -ne [IO.Path]::GetFullPath($dst)) {
                Copy-Item -LiteralPath $src -Destination $dst -Force
                Write-Info ("Скопирован файл: " + $f)
            }
        }
    }
    if (-not (Test-Path -LiteralPath $WatchDir -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $WatchDir | Out-Null
        Write-Info ("Создана папка для сканов: " + $WatchDir)
    } else {
        Write-Info ("Папка для сканов уже есть: " + $WatchDir)
    }

    $target = 'powershell.exe'
    $arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + (Join-Path $InstallDir 'ScanMail.ps1') + '"'

    if (-not $NoShortcuts) {
        $desktop = Join-Path (Get-DesktopDir) 'ScanMail.lnk'
        New-Shortcut $desktop $target $arguments $InstallDir 'ScanMail — отправка сканов'
        Write-Info ("Ярлык на рабочем столе: " + $desktop)

        $startMenuDir = Join-Path (Get-StartMenuDir) 'ScanMail'
        if (-not (Test-Path -LiteralPath $startMenuDir -PathType Container)) { New-Item -ItemType Directory -Force -Path $startMenuDir | Out-Null }
        $startMenu = Join-Path $startMenuDir 'ScanMail.lnk'
        New-Shortcut $startMenu $target $arguments $InstallDir 'ScanMail — отправка сканов'
        Write-Info ("Ярлык в меню «Пуск»: " + $startMenu)
    }

    if ($Autostart) {
        $startup = Join-Path (Get-StartupDir) 'ScanMail.lnk'
        New-Shortcut $startup $target $arguments $InstallDir 'ScanMail — отправка сканов'
        Write-Info ("Добавлено в автозагрузку: " + $startup)
    }

    if (-not (Test-Path -LiteralPath $regPath)) { New-Item -Path $regPath -Force | Out-Null }
    Set-ItemProperty -Path $regPath -Name 'DisplayName' -Value 'ScanMail — отправка сканов'
    Set-ItemProperty -Path $regPath -Name 'DisplayVersion' -Value '1.0'
    Set-ItemProperty -Path $regPath -Name 'Publisher' -Value 'ScanMail'
    Set-ItemProperty -Path $regPath -Name 'InstallLocation' -Value $InstallDir
    Set-ItemProperty -Path $regPath -Name 'UninstallString' -Value ('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $InstallDir 'Setup.ps1') + '" -Uninstall -Silent')
    Set-ItemProperty -Path $regPath -Name 'NoModify' -Value 1 -Type DWord
    Set-ItemProperty -Path $regPath -Name 'NoRepair' -Value 1 -Type DWord

    Write-Info ''
    Write-Info 'ScanMail установлен.'
    Write-Info ("Папка программы: " + $InstallDir)
    Write-Info ("Папка со сканами: " + $WatchDir)
    Write-Info 'Откройте «ScanMail» с рабочего стола, введите настройки и нажмите «Начать наблюдение».'
}

function Uninstall-ScanMail {
    $leave = $false
    $desktop = Join-Path (Get-DesktopDir) 'ScanMail.lnk'
    $startMenuDir = Join-Path (Get-StartMenuDir) 'ScanMail'
    $startMenu = Join-Path $startMenuDir 'ScanMail.lnk'
    $startup = Join-Path (Get-StartupDir) 'ScanMail.lnk'
    Remove-Shortcut $desktop
    Remove-Shortcut $startMenu
    Remove-Shortcut $startup
    if (Test-Path -LiteralPath $startMenuDir -PathType Container) { Remove-Item -LiteralPath $startMenuDir -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $regPath) { Remove-Item -Path $regPath -Recurse -Force -ErrorAction SilentlyContinue }

    if (Test-Path -LiteralPath $InstallDir -PathType Container) {
        $leave = Ask-YesNo ('Удалить папку программы ' + $InstallDir + ' вместе с настройками и журналом?', $Silent)
        if ($leave) {
            Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
            Write-Info ("Папка программы удалена: " + $InstallDir)
        } else {
            Write-Info ("Папка программы оставлена: " + $InstallDir)
        }
    }
    $stateDir = Join-Path $env:LOCALAPPDATA 'ScanMailCanon'
    if ($leave -and (Test-Path -LiteralPath $stateDir -PathType Container)) {
        Remove-Item -LiteralPath $stateDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Info "Удалены настройки и журнал текущего пользователя."
    }
    Write-Info 'ScanMail удалён.'
}

try {
    if ($Uninstall) {
        Uninstall-ScanMail
        exit 0
    }
    if (-not $Silent) {
        Write-Info '=== Установка ScanMail ==='
        $answer = Read-Host ('Папка программы [' + $InstallDir + ']')
        if (-not [string]::IsNullOrWhiteSpace($answer)) { $InstallDir = $answer.Trim().TrimEnd('\') }
        $answer = Read-Host ('Папка для сканов [' + $WatchDir + ']')
        if (-not [string]::IsNullOrWhiteSpace($answer)) { $WatchDir = $answer.Trim().TrimEnd('\') }
        if (-not $Autostart) { $Autostart = Ask-YesNo 'Добавить ScanMail в автозагрузку?', $true }
        if (-not $NoShortcuts) { $NoShortcuts = -not (Ask-YesNo 'Создать ярлыки (рабочий стол и меню «Пуск»)?', $true) }
    }
    Install-ScanMail
    exit 0
} catch {
    Write-Host ('ОШИБКА: ' + $_.Exception.Message)
    if (-not $Silent) { Write-Host 'Нажмите Enter, чтобы закрыть окно.'; Read-Host | Out-Null }
    exit 1
}
