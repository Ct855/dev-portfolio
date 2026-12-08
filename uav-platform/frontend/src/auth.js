/* 登录态存储：token + 用户信息 */
import { reactive } from 'vue'

const TOKEN_KEY = 'uav_token'
const USER_KEY = 'uav_user'

export const getToken = () => localStorage.getItem(TOKEN_KEY) || ''

export const getUser = () => {
  try {
    return JSON.parse(localStorage.getItem(USER_KEY) || 'null')
  } catch {
    return null
  }
}

export const authState = reactive({ user: getUser() })

export const setAuth = (token, user) => {
  localStorage.setItem(TOKEN_KEY, token || '')
  localStorage.setItem(USER_KEY, JSON.stringify(user || {}))
  authState.user = user || null
}

export const setUser = (user) => {
  localStorage.setItem(USER_KEY, JSON.stringify(user || {}))
  authState.user = user || null
}

export const clearAuth = () => {
  localStorage.removeItem(TOKEN_KEY)
  localStorage.removeItem(USER_KEY)
  authState.user = null
}

export const isLoggedIn = () => !!getToken()

export const isAdmin = () => (getUser() || {}).role === 'ADMIN'

/* 角色能力表：与后端 requireRole 对齐，用于隐藏当前角色无权执行的操作 */
export const CAP_ROLES = {
  archiveWrite: ['FLEET', 'ADMIN'],
  // 电池档案维护与评估：电池管理员
  batteryAdmin: ['BATTERY', 'ADMIN'],
  batteryOps: ['BATTERY', 'ADMIN'],
  batteryReplace: ['BATTERY', 'ENGINEER', 'ADMIN'],
  costAll: ['FLEET', 'ADMIN'],
  flightWrite: ['OPERATOR', 'ENGINEER', 'ADMIN'],
  flightAudit: ['ENGINEER', 'FLEET', 'ADMIN'],
  inventoryOps: ['BATTERY', 'ENGINEER', 'ADMIN'],
  inventoryAdmin: ['BATTERY', 'ADMIN'],
  orderManage: ['ENGINEER', 'FLEET', 'ADMIN'],
  // 工单创建与送审：只有维修工程师（管理员兜底）
  orderCreate: ['ENGINEER', 'ADMIN'],
  orderApprove: ['FLEET', 'ADMIN'],
  // 工单处理类动作（开工/完工/检验/归档）只给工程师与管理员
  orderHandle: ['ENGINEER', 'ADMIN'],
  // 保养计划维护（新增/重算）
  planWrite: ['FLEET', 'ADMIN'],
  // 故障登记与流转：维修工程师；忽略可由机队管理员执行
  faultHandle: ['ENGINEER', 'ADMIN'],
  faultIgnore: ['ENGINEER', 'FLEET', 'ADMIN'],
}

export const currentRole = () => (authState.user || getUser() || {}).role || ''

export const can = (cap) => {
  const role = currentRole()
  if (!role) return false
  if (role === 'ADMIN') return true
  return (CAP_ROLES[cap] || []).includes(role)
}

export const ROLE_LABEL = {  ADMIN: '系统管理员',
  FLEET: '机队管理员',
  ENGINEER: '维修工程师',
  OPERATOR: '操作员',
  BATTERY: '电池与备件管理员',
}
export const roleText = (role) => ROLE_LABEL[role] || '机务人员'
