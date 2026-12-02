#!/usr/bin/env bash
df -Pk / | awk 'NR==2 {printf "%.1f/%.1f ГБ\n", $2/1024/1024, $4/1024/1024}'
