# Stage: create base image with Node.js and working directory
FROM node:22-alpine AS base
WORKDIR /usr/local/app

# Stage: Build client
FROM base AS client-build
COPY ["client/package.json", "client/package-lock.json", ".npmrc", "./"]
RUN npm ci
COPY ["client/index.html", "client/vite.config.js", "./"]
COPY ["client/public", "./public"]
COPY ["client/src", "./src"]
RUN npm run build

# Stage: Compile sqlite3 native binary in an isolated stage
FROM base AS sqlite3-build
RUN apk add --no-cache python3 py3-setuptools make g++
COPY ["backend/package.json", "backend/package-lock.json", ".npmrc", "./"]
RUN npm ci && cd node_modules/sqlite3 && ../.bin/node-gyp rebuild

# Stage: Test backend
FROM base AS backend-test
COPY ["backend/package.json", "backend/package-lock.json", ".npmrc", "./"]
RUN npm ci
COPY --from=sqlite3-build ["/usr/local/app/node_modules/sqlite3/build", "./node_modules/sqlite3/build"]
COPY ["backend/spec", "./spec"]
COPY ["backend/src", "./src"]
RUN npm run test

# Final stage
FROM base AS final
ENV NODE_ENV=production

RUN addgroup -S dockerusergroup && adduser -S conglt -G dockerusergroup \
    && mkdir -p /etc/todos && chown conglt:dockerusergroup /etc/todos

COPY --chown=conglt:dockerusergroup --from=backend-test ["/usr/local/app/package.json", "/usr/local/app/package-lock.json", "/usr/local/app/.npmrc", "./"]
RUN npm ci --omit=dev && rm -f .npmrc && npm cache clean --force

COPY --chown=conglt:dockerusergroup --from=sqlite3-build ["/usr/local/app/node_modules/sqlite3/build", "./node_modules/sqlite3/build"]
COPY --chown=conglt:dockerusergroup ["backend/src", "./src"]
COPY --chown=conglt:dockerusergroup --from=client-build ["/usr/local/app/dist", "./src/static"]

USER conglt

EXPOSE 3000
CMD ["node", "src/index.js"]