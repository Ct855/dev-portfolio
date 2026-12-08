import axios from 'axios'
import { getToken, clearAuth } from '../auth'

/* 每个微服务一个 axios 实例：baseURL 走 nginx 网关（生产）/ Vite 代理 */
const make = (prefix) => {
  const ins = axios.create({ baseURL: prefix + '/api', timeout: 20000 })

  ins.interceptors.request.use((cfg) => {
    const token = getToken()
    if (token) {
      cfg.headers.Authorization = 'Bearer ' + token
    }
    // 角色头：生产由 nginx 用令牌里的角色覆盖
    // 否则 npm run dev 下所有角色门禁都会因“无角色头”而放行。
    const u = (typeof localStorage !== 'undefined' && JSON.parse(localStorage.getItem('uav_user') || 'null')) || null
    if (u && u.role) {
      cfg.headers['X-Auth-Role'] = u.role
    }
    return cfg
  })

  ins.interceptors.response.use(
    (res) => res,
    (err) => {
      const status = err.response && err.response.status
      if (status === 401) {
        clearAuth()
        const here = window.location.pathname + window.location.search
        if (!here.startsWith('/login')) {
          window.location.href = '/login?redirect=' + encodeURIComponent(here)
        }
        err.message = '登录已过期，请重新登录'
        return Promise.reject(err)
      }
      // 后端统一以纯文本（或 {"error": "..."}）返回错误信息
      const body = err.response && err.response.data
      err.message =
        (typeof body === 'string' && body) ||
        (body && (body.message || body.error)) ||
        err.message ||
        '请求失败'
      return Promise.reject(err)
    }
  )
  return ins
}

export const authApi = make('/auth')                // 认证与用户管理
export const archiveApi = make('/archive')          // 无人机档案 + 保险年检（故障已迁至维保计划服务）
export const flightApi = make('/flight')            // 飞行数据
export const maintenanceApi = make('/maintenance')  // 保养计划 + 维修工单
export const batteryApi = make('/battery')          // 电池管理
export const inventoryApi = make('/inventory')      // 备件库存
export const costApi = make('/cost')                // 成本统计 + 健康度报表
