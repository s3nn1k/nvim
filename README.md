# nvim

Конфиг Neovim 0.12 в стиле native-first: сначала нативные возможности (LSP,
completion, диагностика, quickfix, folds), плагины закрывают только пробелы.
Основной сценарий - ревью кода и агентная разработка: Go, TypeScript, Python,
Lua, SQL, markdown.

## Установка

Требования: Neovim >= 0.12; git (vim.pack), curl, unzip (treesitter); Node.js
(LSP-серверы).

```sh
git clone https://github.com/s3nn1k/nvim.git ~/.config/nvim
make install     # scripts/install.sh: Fedora или macOS по uname
```

Установщик ставит системные зависимости и LSP-серверы (gopls, tsserver, pyright,
luals, bashls, ShellCheck). Плагины и парсеры ставятся при первом запуске;
версии зафиксированы в `nvim-pack-lock.json`.

## Разработка

```sh
make fmt   # stylua
make lint  # stylua --check + bash -n/shellcheck по установщикам
```
