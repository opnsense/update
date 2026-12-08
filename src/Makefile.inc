upgrade: all install clean

BINDIR=			${PREFIX}/sbin
MANDIR=			${PREFIX}/share/man/man

VERSIONBIN=		/usr/local/sbin/opnsense-version
FREEBSDBIN=		/bin/freebsd-version

.if exists(${VERSIONBIN})
# Latch on to installed base set which is the most likely
# candidate for the current version as the kernel could
# always be a test kernel issued or locked below current
# for driver reasons.
_UPDATE_RELEASE!=	${VERSIONBIN} -v base
_UPDATE_SERIES!=	${VERSIONBIN} -V
.endif

.if exists(${FREEBSDBIN})
_UPDATE_FREEBSD!=	${FREEBSDBIN} -u
.endif

UPDATE_FREEBSD?=	${_UPDATE_FREEBSD}
UPDATE_RELEASE?=	${_UPDATE_RELEASE}

__UPDATE_SERIES=	${UPDATE_RELEASE:S/./ /g}
_UPDATE_SERIES?=	${__UPDATE_SERIES:[1]}.${__UPDATE_SERIES:[2]}
UPDATE_SERIES?=		${_UPDATE_SERIES}

BOOTSTRAP_RELEASE?=	${_UPDATE_SERIES}
BOOTSTRAP_FREEBSD?=	${UPDATE_FREEBSD:S/-/ /g:[1]}

.if "${BOOTSTRAP_RELEASE}" == "."
.error BOOTSTRAP_RELEASE not set, cannot continue
.endif

.if "${BOOTSTRAP_FREEBSD}" == ""
.error BOOTSTRAP_FREEBSD not set, cannot continue
.endif
