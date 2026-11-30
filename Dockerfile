# Minimal Postfix image: Alpine packages, no baked-in mail configuration.
# The deployment mounts main.cf, master.cf and lookup tables into /etc/postfix.

# Pinned to an exact release so builds are reproducible; Dependabot bumps it.
FROM alpine:3.24.4

# Postfix release series to install. Patch releases and Alpine package rebuilds
# within the series are picked up on every (scheduled) rebuild; a new series is
# a deliberate change here. All postfix packages must come from the same build,
# because the dictionary modules share the ABI of the main package.
ARG POSTFIX_SERIES=3.11

# lmdb, texthash, inline, regexp etc. ship in the main package; mysql and pcre
# are separate dictionary modules. tzdata makes TZ / /etc/localtime work on musl.
RUN apk add --no-cache \
      ca-certificates \
      postfix~=${POSTFIX_SERIES} \
      postfix-mysql~=${POSTFIX_SERIES} \
      postfix-pcre~=${POSTFIX_SERIES} \
      tzdata \
    # Fail the build loudly if the series pin did not hold.
    && case "$(postconf -h mail_version)" in \
         "${POSTFIX_SERIES}".*) ;; \
         *) echo "expected Postfix ${POSTFIX_SERIES}.x, got $(postconf -h mail_version)" >&2; exit 1 ;; \
       esac \
    # Sensible container defaults for the stock config; a mounted main.cf
    # replaces them and should set maillog_file itself.
    && postconf -e \
         maillog_file=/dev/stdout \
         inet_interfaces=all \
         inet_protocols=all \
    # The stock alias_maps points at an LMDB file that apk does not build.
    && newaliases

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

EXPOSE 25 465 587

VOLUME ["/var/spool/postfix"]

# Checks that the master process is alive. `postfix status` would work too,
# but it writes a log line on every probe.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD kill -0 $(cat /var/spool/postfix/pid/master.pid) 2>/dev/null || exit 1

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["postfix", "start-fg"]
