# syntax=docker/dockerfile:1

FROM debian:trixie-slim AS builder

RUN apt-get update \
    && apt-get install -y --no-install-recommends clang curl ca-certificates git \
    && rm -rf /var/lib/apt/lists/*

# Blood 0.0.23, verified against the release SHA256SUMS.txt (see blood skill).
ARG BLOOD_VERSION=0.0.23
RUN set -eu; \
    case "$(uname -m)" in \
      x86_64) host=linux-x86_64 ;; \
      aarch64|arm64) host=linux-arm64 ;; \
      *) echo "no prebuilt blood for $(uname -m)" >&2; exit 1 ;; \
    esac; \
    archive="blood-$BLOOD_VERSION-$host.tar.gz"; \
    base="https://github.com/anomalyco/blood/releases/download/v$BLOOD_VERSION"; \
    curl -fsSL "$base/$archive" -o "/tmp/$archive"; \
    curl -fsSL "$base/SHA256SUMS.txt" -o /tmp/SHA256SUMS.txt; \
    cd /tmp && grep "  $archive\$" SHA256SUMS.txt > archive.sha256 && sha256sum -c archive.sha256; \
    mkdir -p /opt/blood && tar -xzf "/tmp/$archive" -C /opt/blood
ENV PATH="/opt/blood:$PATH"

WORKDIR /src
COPY package.blood package.lock main.blood ./

RUN blood pkg fetch \
    && blood check \
    && blood lint \
    && blood test \
    && blood build -o /out/todo

FROM debian:trixie-slim AS runtime

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system app && useradd --system --gid app --no-create-home app
COPY --from=builder /out/todo /usr/local/bin/todo
USER app
EXPOSE 8080
CMD ["/usr/local/bin/todo"]
