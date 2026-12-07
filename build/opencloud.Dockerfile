# Upstream's stock image with only /usr/bin/opencloud replaced by a build of the patched source.
# Build steps follow upstream's own Dockerfile and opencloud/docker/Dockerfile.multiarch.
ARG NODE_IMAGE
ARG GO_IMAGE
ARG BASE_IMAGE

FROM ${NODE_IMAGE} AS generate
COPY . /opencloud
WORKDIR /opencloud
# The context has no .git (upstream's .dockerignore), but the web assets step runs `git clean`,
# which must see the source as tracked files, including ones upstream force-adds past .gitignore.
RUN git init -q . && git add -Af . && make node-generate-prod

FROM ${GO_IMAGE} AS build
ARG VERSION
COPY --from=generate /opencloud /opencloud
WORKDIR /opencloud
RUN make go-generate
RUN sh -ex .fork-tests.sh
RUN make -C opencloud release-linux-docker-amd64 DIST=/dist VERSION="$VERSION" EDITION=rolling

FROM ${BASE_IMAGE}
COPY --from=build /dist/binaries/opencloud-linux-amd64 /usr/bin/opencloud
