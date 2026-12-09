FROM node:22-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends git ripgrep python3 curl jq \
 && rm -rf /var/lib/apt/lists/* \
 && npm install -g @opencode/cli
WORKDIR /work
