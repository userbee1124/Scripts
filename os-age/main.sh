#!/usr/bin/env bash
# os-age: показывает примерный возраст установленной ОС (Linux, macOS, FreeBSD)
# Использование: os-age.sh [-d | -h]
#   -d  вывести только количество дней
#   -h  справка

set -euo pipefail
export LC_ALL=C

ts=""
source_name=""

# Принимает значение, только если это положительное число
try() {
    [[ -z $ts && $1 =~ ^[0-9]+$ ]] && (( $1 > 0 )) || return 0
    ts=$1
    source_name=$2
}

mtime() { stat -c %Y "$1" 2>/dev/null || true; }

detect() {
    case "$(uname -s)" in
        Darwin)
            local f=/var/db/.AppleSetupDone
            [[ -e $f ]] && try "$(stat -f %m "$f")" "$f"
            try "$(stat -f %B / 2>/dev/null || true)" "дата создания /"
            ;;
        FreeBSD)
            try "$(stat -f %B / 2>/dev/null || true)" "дата создания /"
            ;;
        Linux)
            # Следы установщика
            local p
            for p in /var/log/installer /var/log/anaconda; do
                [[ -e $p ]] && try "$(mtime "$p")" "$p"
            done

            # Arch: первая запись в логе pacman
            if [[ -r /var/log/pacman.log ]]; then
                local first
                first=$(sed -n '1s/^\[\([^]]*\)\].*/\1/p' /var/log/pacman.log)
                [[ -n $first ]] &&
                    try "$(date -d "$first" +%s 2>/dev/null || true)" "/var/log/pacman.log"
            fi

            # Время создания корневой ФС (0 или "-", если не поддерживается)
            try "$(stat -c %W / 2>/dev/null || true)" "дата создания /"

            # RPM-системы
            if command -v rpm >/dev/null 2>&1; then
                try "$(rpm -q --qf '%{INSTALLTIME}\n' basesystem 2>/dev/null | head -n1 || true)" "rpm basesystem"
            fi

            # Последний, наименее надёжный вариант
            [[ -d /lost+found ]] && try "$(mtime /lost+found)" "/lost+found"
            ;;
    esac
    return 0
}

format_date() {
    date -d "@$1" '+%Y-%m-%d' 2>/dev/null || date -r "$1" '+%Y-%m-%d'
}

os_name() {
    if [[ -r /etc/os-release ]]; then
        (. /etc/os-release && printf '%s\n' "${PRETTY_NAME:-Linux}")
    elif command -v sw_vers >/dev/null 2>&1; then
        printf 'macOS %s\n' "$(sw_vers -productVersion)"
    else
        uname -sr
    fi
}

main() {
    case "${1:-}" in
        -h|--help) echo "Использование: ${0##*/} [-d | -h]"; return 0 ;;
        ""|-d) ;;
        *) echo "Неизвестный параметр: $1" >&2; return 2 ;;
    esac

    detect
    if [[ -z $ts ]]; then
        echo "Не удалось определить дату установки" >&2
        return 1
    fi

    local days=$(( ($(date +%s) - ts) / 86400 ))

    if [[ ${1:-} == -d ]]; then
        echo "$days"
        return 0
    fi

    echo "Система:    $(os_name)"
    echo "Установлена: $(format_date "$ts")"
    echo "Возраст:    $days дн. (примерно $(( days / 365 )) г. $(( days % 365 / 30 )) мес.)"
    echo "Источник:   $source_name"
}

main "$@"
