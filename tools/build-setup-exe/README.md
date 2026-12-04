# Сборка Setup.exe

`Setup.exe` — это небольшая программа-обёртка (bootstrapper). Она распаковывает
файлы установки во временную папку и запускает `Setup.ps1` через Windows
PowerShell. Вся логика установки находится в `Setup.ps1`, поэтому достаточно
запускать `Setup.cmd` — `Setup.exe` нужен только для удобства.

## Исходники

- `setup_launcher.c` — код bootstrapper'а (Win32, без зависимостей).
- `generate_data.py` — встраивает файлы установки в `setup_data.h`.
- `build.sh` — собирает `Setup.exe` в Linux через Zig.

## Сборка

```sh
pip3 install --user ziglang
./build.sh
```

Файл `setup_data.h` создаётся автоматически и не хранится в репозитории.
