#!/usr/bin/env bash
# fibonacci.sh — print Fibonacci numbers (a quick terminal demo).
#
# Usage:
#   fibonacci.sh [count]          first `count` numbers, space-separated
#   fibonacci.sh [count] --lines  one number per line
#
# `count` defaults to 10 and is capped at 92: F(93) overflows a signed
# 64-bit integer, which is what bash arithmetic uses.
set -euo pipefail

count=10
one_per_line=0

for arg in "$@"; do
    case $arg in
        --lines|-l) one_per_line=1 ;;
        -h|--help)
            sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            if [[ $arg =~ ^[0-9]+$ ]]; then
                count=$arg
            else
                printf 'error: not a number: %s (try --help)\n' "$arg" >&2
                exit 2
            fi
            ;;
    esac
done

if ((count < 1)); then
    printf 'error: count must be at least 1\n' >&2
    exit 2
fi
if ((count > 92)); then
    printf 'note: count capped at 92 (64-bit limit)\n' >&2
    count=92
fi

a=0
b=1
for ((i = 0; i < count; i++)); do
    if ((i > 0)); then
        if ((one_per_line)); then
            printf '\n'
        else
            printf ' '
        fi
    fi
    printf '%s' "$a"
    # Plain assignments: ((a, b = b, a + b)) would return 1 when the
    # result is 0 and trip `set -e`.
    next=$((a + b))
    a=$b
    b=$next
done
printf '\n'
