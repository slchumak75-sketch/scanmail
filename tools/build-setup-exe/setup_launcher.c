/*
 * Setup.exe —  bootstrapper for the ScanMail installer.
 *
 * Extracts the embedded installer files to a temporary folder and runs
 * Setup.ps1 with Windows PowerShell. The real installation logic lives in
 * Setup.ps1, so this executable only removes the need to open a console
 * manually. Built with: zig cc -target x86_64-windows-gnu -mwindows
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <wchar.h>
#include <wctype.h>
#include "setup_data.h"

static int contains_ci(const wchar_t *haystack, const wchar_t *needle) {
    wchar_t h[8192];
    wchar_t n[256];
    size_t i;
    if (!haystack || !needle) return 0;
    if (wcslen(haystack) >= sizeof(h) / sizeof(h[0])) return 0;
    if (wcslen(needle) >= sizeof(n) / sizeof(n[0])) return 0;
    wcscpy(h, haystack);
    wcscpy(n, needle);
    for (i = 0; h[i]; i++) h[i] = (wchar_t)towlower(h[i]);
    for (i = 0; n[i]; i++) n[i] = (wchar_t)towlower(n[i]);
    return wcsstr(h, n) != NULL;
}

static int utf8_to_wide(const char *utf8, wchar_t *out, int outLen) {
    return MultiByteToWideChar(CP_UTF8, 0, utf8, -1, out, outLen);
}

static int write_embedded_files(const wchar_t *dir) {
    int i;
    for (i = 0; i < (int)EMBEDDED_COUNT; i++) {
        wchar_t name[MAX_PATH];
        wchar_t path[MAX_PATH];
        HANDLE h;
        DWORD written = 0;
        if (utf8_to_wide(embedded_files[i].name, name, MAX_PATH) == 0) return 0;
        if (wcslen(dir) + 1 + wcslen(name) >= MAX_PATH) return 0;
        wcscpy(path, dir);
        wcscat(path, L"\\");
        wcscat(path, name);
        h = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS,
                        FILE_ATTRIBUTE_NORMAL, NULL);
        if (h == INVALID_HANDLE_VALUE) return 0;
        if (!WriteFile(h, embedded_files[i].data, embedded_files[i].size,
                       &written, NULL) || written != embedded_files[i].size) {
            CloseHandle(h);
            return 0;
        }
        CloseHandle(h);
    }
    return 1;
}

static void delete_dir(const wchar_t *dir) {
    wchar_t pattern[MAX_PATH];
    wchar_t path[MAX_PATH];
    WIN32_FIND_DATAW fd;
    HANDLE h;
    if (wcslen(dir) + 2 >= MAX_PATH) return;
    wcscpy(pattern, dir);
    wcscat(pattern, L"\\*");
    h = FindFirstFileW(pattern, &fd);
    if (h != INVALID_HANDLE_VALUE) {
        do {
            if (wcscmp(fd.cFileName, L".") == 0 || wcscmp(fd.cFileName, L"..") == 0)
                continue;
            if (wcslen(dir) + 1 + wcslen(fd.cFileName) >= MAX_PATH) continue;
            wcscpy(path, dir);
            wcscat(path, L"\\");
            wcscat(path, fd.cFileName);
            if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
                delete_dir(path);
            } else {
                DeleteFileW(path);
            }
        } while (FindNextFileW(h, &fd));
        FindClose(h);
    }
    RemoveDirectoryW(dir);
}

int WINAPI WinMain(HINSTANCE hInstance, HINSTANCE hPrevInstance,
                   LPSTR lpCmdLine, int nShowCmd) {
    wchar_t temp[MAX_PATH];
    wchar_t dir[MAX_PATH];
    wchar_t cmd[8192];
    wchar_t setup[MAX_PATH];
    const wchar_t *commandLine;
    int uninstall = 0;
    int silent = 0;
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    DWORD exitCode = 1;
    DWORD tempLen;
    (void)hInstance;
    (void)hPrevInstance;
    (void)lpCmdLine;
    (void)nShowCmd;

    commandLine = GetCommandLineW();
    uninstall = contains_ci(commandLine, L"uninstall");
    silent = contains_ci(commandLine, L"silent");

    tempLen = GetTempPathW(MAX_PATH, temp);
    if (tempLen == 0 || tempLen >= MAX_PATH) {
        MessageBoxW(NULL, L"Не удалось получить временную папку.", L"ScanMail",
                    MB_OK | MB_ICONERROR);
        return 1;
    }
    if (wcslen(temp) + 32 >= MAX_PATH) {
        MessageBoxW(NULL, L"Слишком длинный путь к временной папке.", L"ScanMail",
                    MB_OK | MB_ICONERROR);
        return 1;
    }
    wcscpy(dir, temp);
    wcscat(dir, L"ScanMailSetup_");
    {
        wchar_t suffix[32];
        swprintf(suffix, 32, L"%lu", (unsigned long)(GetTickCount64() & 0xffffffffUL));
        wcscat(dir, suffix);
    }
    if (!CreateDirectoryW(dir, NULL) && GetLastError() != ERROR_ALREADY_EXISTS) {
        MessageBoxW(NULL, L"Не удалось создать временную папку.", L"ScanMail",
                    MB_OK | MB_ICONERROR);
        return 1;
    }

    if (!write_embedded_files(dir)) {
        delete_dir(dir);
        MessageBoxW(NULL, L"Не удалось распаковать файлы установки.", L"ScanMail",
                    MB_OK | MB_ICONERROR);
        return 1;
    }

    if (wcslen(dir) + 1 + 10 >= MAX_PATH) {
        delete_dir(dir);
        MessageBoxW(NULL, L"Слишком длинный путь.", L"ScanMail",
                    MB_OK | MB_ICONERROR);
        return 1;
    }
    wcscpy(setup, dir);
    wcscat(setup, L"\\Setup.ps1");

    wcscpy(cmd, L"powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File \"");
    wcscat(cmd, setup);
    wcscat(cmd, L"\" -SourceDir \"");
    wcscat(cmd, dir);
    wcscat(cmd, L"\"");
    if (uninstall) wcscat(cmd, L" -Uninstall");
    if (silent) wcscat(cmd, L" -Silent");

    ZeroMemory(&si, sizeof(si));
    si.cb = sizeof(si);
    ZeroMemory(&pi, sizeof(pi));
    if (!CreateProcessW(NULL, cmd, NULL, NULL, FALSE, 0, NULL, dir, &si, &pi)) {
        delete_dir(dir);
        MessageBoxW(NULL, L"Не удалось запустить PowerShell. Он должен быть установлен в Windows.", L"ScanMail",
                    MB_OK | MB_ICONERROR);
        return 1;
    }
    WaitForSingleObject(pi.hProcess, INFINITE);
    GetExitCodeProcess(pi.hProcess, &exitCode);
    CloseHandle(pi.hProcess);
    CloseHandle(pi.hThread);

    delete_dir(dir);

    if (exitCode == 0) {
        MessageBoxW(NULL, L"Установка ScanMail завершена.", L"ScanMail",
                    MB_OK | MB_ICONINFORMATION);
    } else {
        MessageBoxW(NULL, L"Установка не завершена. Проверьте сообщения PowerShell.", L"ScanMail",
                    MB_OK | MB_ICONWARNING);
    }
    return (int)exitCode;
}
