FROM node:20-alpine

WORKDIR /workspace/core/backend
COPY package.json ./
RUN npm install --omit=dev

COPY src ./src
USER node

EXPOSE 3000
HEALTHCHECK --interval=15s --timeout=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:3000/health || exit 1

CMD ["node", "src/server.js"]
