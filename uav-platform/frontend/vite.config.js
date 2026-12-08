import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// 开发态：npm run dev 起 3000，代理到本机 6 个微服务
// 生产态：npm run build 产出 dist/，由 nginx 容器托管并反向代理
export default defineConfig({
  plugins: [vue()],
  server: {
    port: 3000,
    host: true,
    proxy: {
      '/auth': 'http://localhost:8107',
      '/archive': 'http://localhost:8101',
      '/flight': 'http://localhost:8102',
      '/maintenance': 'http://localhost:8103',
      '/battery': 'http://localhost:8104',
      '/inventory': 'http://localhost:8105',
      '/cost': 'http://localhost:8106',
    },
  },
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    chunkSizeWarningLimit: 2000,
  },
})