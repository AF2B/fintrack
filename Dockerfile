# The whole platform in one image. The first word of the command chooses the service.
#
# The program has everything that it needs, so nothing else comes along: no shell and no
# package that would have to be updated.
FROM gcr.io/distroless/static-debian12:nonroot

ARG DISTRIBUTION
COPY ${DISTRIBUTION}/fintrack ${DISTRIBUTION}/typst /
COPY ${DISTRIBUTION}/fonts /fonts

ENV TYPST_BINARY=/typst FONTS_DIR=/fonts
ENTRYPOINT ["/fintrack"]
