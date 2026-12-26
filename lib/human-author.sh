# human-author loader. POSIX sh.
# HA_LIBDIR is the directory that contains this file.

if [ -z "${HA_LIBDIR-}" ]; then
	HA_LIBDIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
fi

. "$HA_LIBDIR/ha-config.sh"
. "$HA_LIBDIR/ha-match.sh"
. "$HA_LIBDIR/ha-sanitize.sh"
. "$HA_LIBDIR/ha-identity.sh"
. "$HA_LIBDIR/ha-check.sh"
. "$HA_LIBDIR/ha-chain.sh"
. "$HA_LIBDIR/ha-doctor.sh"
