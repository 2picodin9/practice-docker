FROM node:22-alpine AS base
WORKDIR /usr/local/app

RUN addgroup -S dockerusergroup \
    && adduser -S conglt -G dockerusergroup \
    && chown -R conglt:dockerusergroup /usr/local/app

FROM base AS client-app

USER conglt

COPY --chown=conglt:dockerusergroup ["client/package.json", "client/package-lock.json", ".npmrc", "./"]

RUN npm ci \
    && npm cache clean --force

COPY --chown=conglt:dockerusergroup ["client/index.html", "client/vite.config.js", "./"]
COPY --chown=conglt:dockerusergroup ["client/public", "./public"]
COPY --chown=conglt:dockerusergroup ["client/src", "./src"]
    
CMD ["npm", "run", "dev"]

FROM base AS sqlite3-build

RUN apk add --no-cache python3 py3-setuptools make g++

COPY ["backend/package.json", "backend/package-lock.json", ".npmrc", "./"]

RUN npm ci && cd node_modules/sqlite3 && ../.bin/node-gyp rebuild

FROM base AS backend-test

COPY ["backend/package.json", "backend/package-lock.json", ".npmrc", "./"]

RUN npm ci

COPY --chown=conglt:dockerusergroup --from=sqlite3-build ["/usr/local/app/node_modules/sqlite3/build", "./node_modules/sqlite3/build"]
COPY --chown=conglt:dockerusergroup ["backend/spec", "./spec"]
COPY --chown=conglt:dockerusergroup ["backend/src", "./src"]

RUN npm run test

FROM base AS backend-app

RUN apk add --no-cache curl

USER conglt

COPY --chown=conglt:dockerusergroup ["backend/package.json", "backend/package-lock.json", ".npmrc", "./"]

RUN npm ci --omit=dev \
    && npm cache clean --force

COPY --chown=conglt:dockerusergroup --from=backend-test ["/usr/local/app/node_modules/sqlite3/build", "./node_modules/sqlite3/build"]
COPY --chown=conglt:dockerusergroup ["backend/src", "./src"]

CMD ["node", "src/index.js"]

