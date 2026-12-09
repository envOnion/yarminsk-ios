#!/usr/bin/env bash
set -e

FORBIDDEN_PATTERN="(hook|kalyan|tabak|tobac|smok|vape|курит|кальян|табак|парит)"

echo "🔍 Проверка кодовой базы и ресурсов на отсутствие запрещенных слов..."

# Исходная политика сохраняет юридическое имя оператора и его контакты.
# Единственный разрешённый контакт маскируется перед повторной проверкой строки:
# любые другие совпадения, даже в той же строке, по-прежнему приводят к ошибке.
# Компилятор проверяет весь menu.json и допускает только согласованное
# название одного завтрака с конкретным ID в разделе завтраков.
python3 scripts/menu.py --check
command -v rg >/dev/null
MATCHES=$(rg --glob '!Resources/Content/menu.json' -n -i --glob '!GoogleService-Info.plist' --glob '!privacy-policy.json' \
    "$FORBIDDEN_PATTERN" Sources Resources 2>/dev/null \
    | sed 's/kalyannaviesd@gmail\.com/[operator-contact]/g' \
    | rg -i "$FORBIDDEN_PATTERN" || true)

if [ -n "$MATCHES" ]; then
    echo "❌ ОШИБКА: Обнаружены запрещенные слова в проекте:"
    echo "$MATCHES"
    exit 1
fi

echo "✅ Проверка пройдена успешно: запрещенных слов не обнаружено."
exit 0
