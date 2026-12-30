#!/bin/sh
# Only synthetic read-only fixture. Never forward unknown commands.
[ "$1" = hospital ] && [ "$2" = messages ] || exit 99
case "$3" in
 synthetic-a|synthetic-b)
  sleep 0.7
  printf '[{"direction":"incoming","body":"%s"}]\n' "$3"
  ;;
 synthetic-failure) sleep 0.2; exit 3 ;;
 synthetic-malformed) sleep 0.2; printf 'not a JSON array\n' ;;
 *) exit 99 ;;
esac
