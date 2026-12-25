# RebarViz 容器化部署（适配 RK3568 / ARM64 + 小内存环境）
# 运行约 200~400MB，构建期峰值 1~2GB：1G 可用内存请配合 2~4G swap 或外部构建（见说明）
# 用法：把 RebarViz 源码放在本文件所在目录，然后 docker compose up -d --build

# 用 slim(glibc) 而非 alpine(musl)：Next.js 16 Turbopack/SWC 的 arm64 原生二进制对 glibc 支持更稳
FROM node:22-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci

FROM node:22-slim AS builder
WORKDIR /app
# 关键：next.config.ts 中 isProd && !isNetlify && !isVercel 会触发静态导出 + basePath '/RebarViz'
# 设 NETLIFY=1 可关闭静态导出、basePath 置空，从而用 next start 提供完整服务（含 /api/chat 代理）
ENV NETLIFY=1
ENV NEXT_TELEMETRY_DISABLED=1
# 构建在 GitHub Actions arm64 runner（内存充足）上进行，放宽堆上限避免 OOM
ENV NODE_OPTIONS=--max-old-space-size=4096
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:22-slim AS runner
WORKDIR /app
ENV NODE_ENV=production
ENV NETLIFY=1
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/next.config.ts ./next.config.ts
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/.next ./.next
COPY --from=builder /app/public ./public
EXPOSE 3000
CMD ["npm", "run", "start"]
