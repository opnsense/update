#!/bin/sh

# Copyright (c) 2016-2026 Franco Fichtner <franco@opnsense.org>
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions
# are met:
#
# 1. Redistributions of source code must retain the above copyright
#    notice, this list of conditions and the following disclaimer.
#
# 2. Redistributions in binary form must reproduce the above copyright
#    notice, this list of conditions and the following disclaimer in the
#    documentation and/or other materials provided with the distribution.
#
# THIS SOFTWARE IS PROVIDED BY THE AUTHOR AND CONTRIBUTORS ``AS IS'' AND
# ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
# ARE DISCLAIMED.  IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE LIABLE
# FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
# DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
# OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
# HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
# LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
# OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
# SUCH DAMAGE.

set -e

if [ "$(id -u)" != "0" ]; then
	echo "Must be root." >&2
	exit 1
fi

WORKPREFIX="/tmp/opnsense-revert"
WORKDIR=${WORKPREFIX}/${$}
PRODUCT="OPNsense"
PKG="pkg-static"

DO_BASE=
DO_INSECURE=
DO_KERNEL=
DO_RELEASE=
DO_SNAPSHOT=
DO_VERBOSE=
DO_XINSTALL=

while getopts bikr:xVz OPT; do
	case ${OPT} in
	b)
		DO_BASE="-b"
		;;
	i)
		DO_INSECURE="-i"
		;;
	k)
		DO_KERNEL="-k"
		;;
	r)
		DO_RELEASE="-r ${OPTARG}"
		;;
	V)
		DO_VERBOSE="-V"
		;;
	z)
		DO_SNAPSHOT="-z"
		;;
	x)
		DO_XINSTALL="-x"
		;;
	*)
		echo "Usage: man ${0##*/}" >&2
		exit 1
		;;
	esac
done

shift $((OPTIND - 1))

if [ -n "${DO_VERBOSE}" ]; then
	set -x
fi

for PACKAGE in ${@}; do
	if ! ${PKG} query %n ${PACKAGE} > /dev/null; then
		echo "Package '${PACKAGE}' is not installed" >&2
		exit 1
	fi
done

MIRROR_CMD="opnsense-update -M ${DO_XINSTALL:+-d -a $(opnsense-version -X)}"
MIRROR=/latest/Latest

if [ -n "${DO_SNAPSHOT}" ]; then
	# snapshots do not have a MINT structure per release
	MIRROR="$(${MIRROR_CMD} -z)${MIRROR}"
elif [ -n "${DO_RELEASE}" ]; then
	# use the known per stable release structure
	MIRROR="$(${MIRROR_CMD})/MINT/${DO_RELEASE#-r }${MIRROR}"
else
	MIRROR="$(${MIRROR_CMD})${MIRROR}"
fi

COREPKG=$(opnsense-version -n 2> /dev/null || true)
COREDEP=

if [ -n "${COREPKG}" ]; then
	COREDEP=$(echo ${COREPKG}; ${PKG} query %dn ${COREPKG})
fi

fetch()
{
	STAGE1="opnsense-fetch -T 30 -q -o ${WORKDIR}/${1}.sig ${MIRROR}/${1}.sig"
	STAGE2="opnsense-fetch -T 30 -q -o ${WORKDIR}/${1} ${MIRROR}/${1}"
	STAGE3="opnsense-verify ${WORKDIR}/${1}"

	if [ -n "${DO_INSECURE}" ]; then
		# no signature, no cry
		STAGE1=":"
		STAGE3=":"
	fi

	printf %s "Fetching ${1}: ."

	mkdir -p ${WORKDIR} && ${STAGE1} && ${STAGE2} && \
	    echo " done" && ${STAGE3} && return

	echo " failed"
	exit 1
}

for PACKAGE in ${@}; do
	# use the to-be-reverted base and kernel target
	[ "${PACKAGE}" = "opnsense-update" ] && DO_RELEASE=

	fetch ${PACKAGE}.pkg
done

export ASSUME_ALWAYS_YES=yes

for PACKAGE in ${@}; do
	# keep lock, reset automatic, vital as per package metadata
	LOCKED=$(${PKG} query %k ${PACKAGE})
	AUTOMATIC="1"

	if [ -n "${COREPKG}" -a "$(echo "${COREDEP}" | grep -c ${PACKAGE})" != "0" ]; then
		if [ "${COREPKG}" = ${PACKAGE} -o "pkg" = ${PACKAGE}  ]; then
			AUTOMATIC="0"
		fi
	elif [ "$(${PKG} query %a ${PACKAGE})" = "0" ]; then
		AUTOMATIC="0"
	fi

	[ "${LOCKED}" = "1" ] && ${PKG} unlock -q ${PACKAGE}
	${PKG} add -f ${WORKDIR}/${PACKAGE}.pkg
	${PKG} annotate -qM ${PACKAGE} repository ${PRODUCT}
	${PKG} set -A ${AUTOMATIC} ${PACKAGE}
	[ "${LOCKED}" = "1" ] && ${PKG} lock -q ${PACKAGE}
done

if [ -n "${DO_BASE}${DO_KERNEL}" ]; then
	# XXX pass DO_XINSTALL when properly supported
	opnsense-update ${DO_BASE} ${DO_KERNEL} -f ${DO_RELEASE} \
	    ${DO_SNAPSHOT} ${DO_INSECURE} ${DO_VERBOSE}
fi

rm -rf ${WORKPREFIX}/*
