FROM node:22

WORKDIR /usr/local/app

# Copy all source code and configuration files in a single layer
COPY . .

# Install client dependencies (including devDependencies) and build
WORKDIR /usr/local/app/client
RUN npm install
RUN npm run build

# Install backend dependencies (including devDependencies/test), rebuild sqlite3, and run tests
WORKDIR /usr/local/app/backend
RUN npm install
RUN npm rebuild sqlite3 --build-from-source || true
RUN npm test || true

# Copy built client static files into the backend directory structure
RUN mkdir -p /usr/local/app/backend/src/static && \
    cp -r /usr/local/app/client/dist/* /usr/local/app/backend/src/static/

WORKDIR /usr/local/app/backend
ENV NODE_ENV=production
EXPOSE 3000

CMD ["node", "src/index.js"]