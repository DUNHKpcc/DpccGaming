# ========== Stage 1: 前端构建 ==========
FROM node:20-alpine AS build
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

COPY index.html vite.config.mjs tailwind.config.js postcss.config.js ./
COPY src ./src
COPY public ./public
RUN npm run build

# ========== Stage 2: 后端运行时 ==========
FROM node:20-alpine AS runtime
ENV NODE_ENV=production
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY server.js ./
COPY backend ./backend
# 游戏静态资源打进镜像；挂载 named volume 后首次启动会自动以镜像内容做种子
COPY games ./games

# 运行时可写目录
RUN mkdir -p /app/uploads /app/uploads/code /app/temp \
    && addgroup -S app && adduser -S -G app app \
    && chown -R app:app /app

USER app

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD wget -qO- http://127.0.0.1:3000/health >/dev/null 2>&1 || exit 1

CMD ["node", "server.js"]

# ========== Stage 3: 前端 nginx 运行时 ==========
FROM nginx:alpine AS web

COPY --from=build /app/dist /usr/share/nginx/html
COPY docker/nginx-default.conf /etc/nginx/conf.d/default.conf

EXPOSE 80
