# ========== 构建阶段：Node 构建 Vue 前端（独立前端工程） ==========
FROM node:20-alpine AS build
WORKDIR /app
COPY package.json .npmrc ./
RUN npm install --registry=https://registry.npmmirror.com
COPY . .
RUN npm run build

# ========== 运行阶段：nginx 托管构建产物 + 反向代理 6 个微服务 ==========
FROM nginx:alpine
COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/nginx.conf
EXPOSE 80