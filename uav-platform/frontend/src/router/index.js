import { createRouter, createWebHistory } from 'vue-router'
import { isLoggedIn, isAdmin, getUser } from '../auth'

/* 登录页 + 10 个功能页（= 10 个用例）+ 用户管理，按微服务分组（与侧栏菜单一致） */
const routes = [
  { path: '/login', name: 'login', component: () => import('../views/LoginView.vue'), meta: { title: '登录', public: true } },
  { path: '/', redirect: '/archive' },
  { path: '/archive', name: 'archive', component: () => import('../views/ArchiveView.vue'), meta: { title: '无人机档案', roles: ['FLEET', 'OPERATOR'] } },
  { path: '/insure', name: 'insure', component: () => import('../views/InsureView.vue'), meta: { title: '保险与年检', roles: ['FLEET'] } },
  { path: '/fault', name: 'fault', component: () => import('../views/FaultView.vue'), meta: { title: '故障与可靠性', roles: ['FLEET', 'ENGINEER'] } },
  { path: '/flight', name: 'flight', component: () => import('../views/FlightView.vue'), meta: { title: '飞行数据', roles: ['OPERATOR', 'ENGINEER', 'FLEET'] } },
  { path: '/maint', name: 'maint', component: () => import('../views/MaintView.vue'), meta: { title: '保养计划', roles: ['FLEET'] } },
  { path: '/wo', name: 'wo', component: () => import('../views/WoView.vue'), meta: { title: '维修工单', roles: ['ENGINEER', 'FLEET'] } },
  { path: '/battery', name: 'battery', component: () => import('../views/BatteryView.vue'), meta: { title: '电池管理', roles: ['BATTERY'] } },
  { path: '/spare', name: 'spare', component: () => import('../views/SpareView.vue'), meta: { title: '备件库存', roles: ['BATTERY'] } },
  { path: '/cost', name: 'cost', component: () => import('../views/CostView.vue'), meta: { title: '成本统计', roles: ['FLEET'] } },
  { path: '/health', name: 'health', component: () => import('../views/HealthView.vue'), meta: { title: '健康度报表', roles: ['FLEET'] } },
  { path: '/users', name: 'users', component: () => import('../views/UsersView.vue'), meta: { title: '用户管理', admin: true } },
  { path: '/:pathMatch(.*)*', redirect: '/archive' },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

router.beforeEach((to) => {
  if (to.meta.public) {
    return isLoggedIn() ? '/archive' : true
  }
  if (!isLoggedIn()) {
    return { path: '/login', query: to.fullPath === '/' ? {} : { redirect: to.fullPath } }
  }
  const role = (getUser() || {}).role
  if (to.meta.admin && !isAdmin()) {
    return '/archive'
  }
  if (to.meta.roles && role !== 'ADMIN' && !to.meta.roles.includes(role)) {
    // 无权访问该页：落到有权限的第一个菜单页，避免点进去全是 403
    const first = routes.find((r) => r.meta && r.meta.roles && (role === 'ADMIN' || r.meta.roles.includes(role)))
    return first ? first.path : '/login'
  }
  return true
})

export default router
