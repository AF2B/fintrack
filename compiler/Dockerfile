# The compiler of the program that is published.
FROM alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

RUN apk add --no-cache \
      bash binutils coreutils curl findutils g++ gcc git gmp-dev gmp-static libffi-dev libpq-dev \
      make musl-dev ncurses-dev openssl-dev openssl-libs-static perl pkgconf tar xz zlib-dev zlib-static

# The library of PostgreSQL needs four others when it goes inside of a program, and whoever
# links it only asks for "pq". This file answers that name with all of them.
RUN cd /usr/lib \
 && mv libpq.a libpq-alone.a \
 && echo "GROUP ( libpq-alone.a libpgcommon_shlib.a libpgport_shlib.a libssl.a libcrypto.a )" > libpq.a

ENV PATH=/root/.ghcup/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN curl --fail --silent --show-error --location --output /usr/local/bin/ghcup \
      https://downloads.haskell.org/~ghcup/x86_64-linux-ghcup \
 && chmod +x /usr/local/bin/ghcup \
 && ghcup install ghc --set 9.12.4 \
 && ghcup install cabal --set 3.16.1.0 \
 && ghcup gc --cache --tmpdirs --share-dir
