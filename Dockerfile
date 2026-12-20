# Build stage
FROM rust:1.93-slim AS builder

WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends pkg-config libssl-dev && rm -rf /var/lib/apt/lists/*

COPY Cargo.toml Cargo.lock ./
# Cache dependencies
RUN mkdir src && echo "fn main() {}" > src/main.rs && cargo build --release && rm -rf src

COPY src/ src/
RUN touch src/main.rs && cargo build --release

# Runtime stage
FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
RUN useradd -r -s /bin/false proxium

WORKDIR /etc/proxium
COPY --from=builder /app/target/release/proxium /usr/local/bin/proxium
COPY config.example.toml /etc/proxium/config.toml

USER proxium
EXPOSE 8123

ENTRYPOINT ["proxium"]
