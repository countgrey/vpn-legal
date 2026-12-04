#!/usr/bin/env bash
# пересобрать и выложить страницу: ./publish.sh "комментарий коммита"
set -e
cd "$(dirname "$0")"
cp -r ../../vpn-tgbot-legal/docs/legal/. docs/legal/
cp ../../vpn-tgbot-legal/scripts/build_legal.py scripts/
python3 scripts/build_legal.py --publish
cp docs/legal/index.html index.html
git add -A && git commit -m "${1:-legal: обновление документов}" && git push
