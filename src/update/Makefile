SCRIPTS=opnsense-update.sh
MAN=	opnsense-update.8

LOCALBASE?=${DESTDIR}/usr/local
PREFIX?=${LOCALBASE}

CLEANFILES=	${SCRIPTS}

${SCRIPTS}: ${SCRIPTS}.in
	sed -e 's|%%BASE%%|${UPDATE_BASE}|g' \
	    -e 's|%%KERNEL%%|${UPDATE_KERNEL}|g' \
	    -e 's|%%RELEASE%%|${UPDATE_RELEASE}|g' \
	    -e 's|%%SERIES%%|${UPDATE_SERIES}|g' \
	    ${.ALLSRC} > ${.TARGET}

.include <bsd.prog.mk>
