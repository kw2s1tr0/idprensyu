FROM node:26-slim

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    unzip \
    procps \
    git && \
    rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://chatgpt.com/codex/install.sh | sh

ENV PATH="/root/.local/bin:${PATH}"

WORKDIR /app