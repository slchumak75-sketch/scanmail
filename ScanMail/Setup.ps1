# Setup.ps1 — установщик ScanMail для Windows 10/11 (Windows PowerShell 5.1).
# Графический установщик с выбором папок. Параметры можно передавать через Setup.cmd.
param(
    [string]$SourceDir = '',
    [string]$InstallDir = '',
    [string]$WatchDir = '',
    [switch]$Autostart,
    [switch]$Silent,
    [switch]$Uninstall,
    [switch]$NoShortcuts,
    [switch]$Launch
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

if (-not $SourceDir) { $SourceDir = $PSScriptRoot }
if (-not $InstallDir) { $InstallDir = 'C:\ScanMail' }
if (-not $WatchDir) { $WatchDir = 'C:\ScanSend' }
$InstallDir = $InstallDir.TrimEnd('\')
$WatchDir = $WatchDir.TrimEnd('\')
$files = @('ScanMail.ps1', 'Запустить.cmd', 'ИНСТРУКЦИЯ.txt', 'Setup.ps1')
$regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ScanMail'

function Write-Info($text) { Write-Host $text }

function Get-DesktopDir { [Environment]::GetFolderPath('Desktop') }
function Get-StartMenuDir { [Environment]::GetFolderPath('StartMenu') }
function Get-StartupDir { Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup' }

function New-Shortcut($path, $target, $arguments, $workDir, $description, $windowStyle = 1) {
    $sh = New-Object -ComObject WScript.Shell
    $sc = $sh.CreateShortcut($path)
    $sc.TargetPath = $target
    $sc.Arguments = $arguments
    $sc.WorkingDirectory = $workDir
    $sc.Description = $description
    $sc.WindowStyle = $windowStyle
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

    $target = Join-Path $InstallDir 'Запустить.cmd'
    $arguments = ''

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
        New-Shortcut $startup $target $arguments $InstallDir 'ScanMail — отправка сканов' 7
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

    if ($Launch) {
        Start-Process (Join-Path $InstallDir 'Запустить.cmd')
    }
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
        if ($Silent) { $leave = $true } else {
            $answer = [Windows.Forms.MessageBox]::Show('Удалить папку программы ' + $InstallDir + ' вместе с настройками и журналом?', 'ScanMail', 'YesNo', 'Question')
            $leave = ($answer -eq 'Yes')
        }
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

function Show-Installer {
    $form = New-Object Windows.Forms.Form
    $form.Text='Установка ScanMail'
    $form.ClientSize=New-Object Drawing.Size(570,270)
    $form.StartPosition='CenterScreen'
    $form.FormBorderStyle='FixedDialog'
    $form.MaximizeBox=$false

    $l1=New-Object Windows.Forms.Label; $l1.Text='Папка программы:'; $l1.SetBounds(15,18,120,22); $form.Controls.Add($l1)
    $script:tbInst=New-Object Windows.Forms.TextBox; $script:tbInst.Text=$InstallDir; $script:tbInst.SetBounds(140,15,320,23); $form.Controls.Add($script:tbInst)
    $script:bInst=New-Object Windows.Forms.Button; $script:bInst.Text='Выбрать…'; $script:bInst.SetBounds(465,13,90,27); $form.Controls.Add($script:bInst)

    $l2=New-Object Windows.Forms.Label; $l2.Text='Папка для сканов:'; $l2.SetBounds(15,53,120,22); $form.Controls.Add($l2)
    $script:tbWatch=New-Object Windows.Forms.TextBox; $script:tbWatch.Text=$WatchDir; $script:tbWatch.SetBounds(140,50,320,23); $form.Controls.Add($script:tbWatch)
    $script:bWatch=New-Object Windows.Forms.Button; $script:bWatch.Text='Выбрать…'; $script:bWatch.SetBounds(465,48,90,27); $form.Controls.Add($script:bWatch)

    $script:cbAuto=New-Object Windows.Forms.CheckBox; $script:cbAuto.Text='Автозапуск с Windows'; $script:cbAuto.Checked=$true; $script:cbAuto.SetBounds(15,85,210,22); $form.Controls.Add($script:cbAuto)
    $script:cbShort=New-Object Windows.Forms.CheckBox; $script:cbShort.Text='Создать ярлыки'; $script:cbShort.Checked=$true; $script:cbShort.SetBounds(15,110,210,22); $form.Controls.Add($script:cbShort)
    $script:cbLaunch=New-Object Windows.Forms.CheckBox; $script:cbLaunch.Text='Запустить ScanMail после установки'; $script:cbLaunch.Checked=$true; $script:cbLaunch.SetBounds(15,135,290,22); $form.Controls.Add($script:cbLaunch)

    $script:bInstall=New-Object Windows.Forms.Button; $script:bInstall.Text='Установить'; $script:bInstall.SetBounds(15,180,120,34); $form.Controls.Add($script:bInstall)
    $script:status=New-Object Windows.Forms.Label; $script:status.SetBounds(145,188,410,22); $form.Controls.Add($script:status)
    $script:progress=New-Object Windows.Forms.ProgressBar; $script:progress.SetBounds(15,225,540,20); $script:progress.Style='Marquee'; $script:progress.Visible=$false; $form.Controls.Add($script:progress)

    $script:bInst.Add_Click({
        $d=New-Object Windows.Forms.FolderBrowserDialog
        $d.Description='Выберите папку для программы ScanMail'
        if (Test-Path -LiteralPath $script:tbInst.Text -PathType Container) { $d.SelectedPath=$script:tbInst.Text }
        if ($d.ShowDialog() -eq 'OK') { $script:tbInst.Text=$d.SelectedPath }
        $d.Dispose()
    })
    $script:bWatch.Add_Click({
        $d=New-Object Windows.Forms.FolderBrowserDialog
        $d.Description='Выберите папку, куда сканер сохраняет PDF'
        if (Test-Path -LiteralPath $script:tbWatch.Text -PathType Container) { $d.SelectedPath=$script:tbWatch.Text }
        if ($d.ShowDialog() -eq 'OK') { $script:tbWatch.Text=$d.SelectedPath }
        $d.Dispose()
    })
    $script:bInstall.Add_Click({
        $script:InstallDir = $script:tbInst.Text.Trim().TrimEnd('\')
        $script:WatchDir = $script:tbWatch.Text.Trim().TrimEnd('\')
        if ([string]::IsNullOrWhiteSpace($script:InstallDir)) { [Windows.Forms.MessageBox]::Show('Укажите папку программы.', 'ScanMail') | Out-Null; return }
        if ([string]::IsNullOrWhiteSpace($script:WatchDir)) { [Windows.Forms.MessageBox]::Show('Укажите папку для сканов.', 'ScanMail') | Out-Null; return }
        $script:bInstall.Enabled=$false
        $script:progress.Visible=$true
        $script:status.Text='Установка…'
        try {
            $script:Autostart = $script:cbAuto.Checked
            $script:NoShortcuts = -not $script:cbShort.Checked
            $script:Launch = $script:cbLaunch.Checked
            Install-ScanMail
            $script:status.Text='Готово.'
            $msg = 'ScanMail установлен.'
            if ($script:Launch) { $msg += "`r`nПрограмма запущена." }
            [Windows.Forms.MessageBox]::Show($msg, 'ScanMail', 'OK', 'Information') | Out-Null
        } catch {
            $script:status.Text='Ошибка'
            [Windows.Forms.MessageBox]::Show('Ошибка установки: ' + $_.Exception.Message, 'ScanMail', 'OK', 'Error') | Out-Null
        } finally {
            $script:progress.Visible=$false
            $script:bInstall.Enabled=$true
        }
    })

    [void]$form.ShowDialog()
}

try {
    if ($Uninstall) {
        if (-not $Silent) {
            $answer=[Windows.Forms.MessageBox]::Show('Удалить ScanMail?', 'ScanMail', 'YesNo', 'Question')
            if ($answer -ne 'Yes') { exit 0 }
        }
        Uninstall-ScanMail
        exit 0
    }
    if ($Silent) {
        Install-ScanMail
        exit 0
    }
    Show-Installer
    exit 0
} catch {
    Write-Host ('ОШИБКА: ' + $_.Exception.Message)
    if (-not $Silent) { [Windows.Forms.MessageBox]::Show('Ошибка: ' + $_.Exception.Message, 'ScanMail', 'OK', 'Error') | Out-Null }
    exit 1
}
