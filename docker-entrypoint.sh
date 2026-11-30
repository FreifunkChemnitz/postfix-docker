#!/bin/sh
# Run optional start hooks, sanity-check the configuration, then hand over to
# the command (default: `postfix start-fg`, the master process in the foreground).
set -eu

if [ -d /docker-entrypoint.d ]; then
  for hook in /docker-entrypoint.d/*.sh; do
    [ -e "$hook" ] || continue
    echo "docker-entrypoint: running $hook"
    sh "$hook"
  done
fi

if [ "${1:-}" = "postfix" ]; then
  # Remove a stale PID file left behind by an unclean stop of this container.
  rm -f /var/spool/postfix/pid/master.pid
  # Fixes ownership/permissions in the (possibly fresh) queue volume and
  # reports configuration problems before the master starts.
  postfix set-permissions >/dev/null 2>&1 || true
  postfix check
fi

exec "$@"
