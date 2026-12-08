<script>
import { ElMessage } from 'element-plus'
import { authApi, maintenanceApi } from './api'
import { authState, clearAuth, getUser, isAdmin, isLoggedIn, roleText, setUser } from './auth'
import { errMsg } from './utils'

export default {
  name: 'App',
  data() {
    return {
      search: '',
      remindCount: 0,
      user: getUser() || {},
      pwdDlg: false,
      pwdForm: { oldPassword: '', newPassword: '', confirm: '' },
      profileDlg: false,
      profileForm: { realName: '', phone: '', email: '' },
      saving: false,
      baseGroups: [
        {
          title: '无人机档案服务',
          items: [
            { id: 'archive', name: '无人机档案', icon: 'Files', roles: ['FLEET', 'OPERATOR'] },
            { id: 'insure', name: '保险与年检', icon: 'Tickets', roles: ['FLEET'] },
            { id: 'fault', name: '故障与可靠性', icon: 'Warning', roles: ['FLEET', 'ENGINEER'] },
          ],
        },
        { title: '飞行数据服务', items: [{ id: 'flight', name: '飞行数据', icon: 'TrendCharts', roles: ['OPERATOR', 'FLEET'] }] },
        {
          title: '维保计划服务',
          items: [
            { id: 'maint', name: '保养计划', icon: 'Calendar', roles: ['FLEET'] },
            { id: 'wo', name: '维修工单', icon: 'Tools', roles: ['ENGINEER', 'FLEET'] },
          ],
        },
        { title: '电池管理服务', items: [{ id: 'battery', name: '电池管理', icon: 'Lightning', roles: ['BATTERY'] }] },
        { title: '备件库存服务', items: [{ id: 'spare', name: '备件库存', icon: 'Box', roles: ['BATTERY'] }] },
        {
          title: '成本统计服务',
          items: [
            { id: 'cost', name: '成本统计', icon: 'Money', roles: ['ADMIN'] },
            { id: 'health', name: '健康度报表', icon: 'DataAnalysis', roles: ['ADMIN'] },
          ],
        },
      ],
      authGroup: { title: '认证授权服务', items: [{ id: 'users', name: '用户管理', icon: 'UserFilled' }] },
    }
  },
  computed: {
    myGroups() {
      const role = (authState.user || {}).role
      if (role === 'ADMIN') return this.baseGroups
      return this.baseGroups
        .map((g) => ({ ...g, items: g.items.filter((it) => !it.roles || it.roles.includes(role)) }))
        .filter((g) => g.items.length > 0)
    },
    isLoginPage() {
      return this.$route.path === '/login'
    },
    inApp() {
      return !this.isLoginPage && isLoggedIn()
    },
    activeMenu() {
      return this.$route.path.slice(1) || 'archive'
    },
    currentName() {
      return this.$route.meta.title || ''
    },
    groups() {
      // 用户管理仅管理员可见
      return (authState.user || {}).role === 'ADMIN' ? [...this.myGroups, this.authGroup] : this.myGroups
    },
    displayName() {
      return this.user.realName || this.user.username || '未登录'
    },
    avatarText() {
      return (this.displayName || 'U').slice(0, 1).toUpperCase()
    },
    isAdminUser() {
      return isAdmin()
    },
  },
  watch: {
    '$route.path'(path) {
      if (path !== '/login' && isLoggedIn()) {
        if (!this.user || !this.user.id) this.loadMe()
        this.refreshBadge()
      }
    },
  },
  created() {
    window.addEventListener('refresh-badge', this.refreshBadge)
  },
  mounted() {
    if (this.inApp) {
      this.loadMe()
      this.refreshBadge()
    }
  },
  beforeUnmount() {
    window.removeEventListener('refresh-badge', this.refreshBadge)
  },
  methods: {
    roleText,
    onMenu(id) {
      if (id !== this.$route.path.slice(1)) this.$router.push('/' + id)
      this.refreshBadge()
    },
    goSearch() {
      this.$router.push('/archive')
    },
    loadMe() {
      authApi.get('/me')
        .then((r) => {
          this.user = r.data
          setUser(r.data)
          // 角色被管理员改动后，若已无权限访问当前页则回首页
          if (this.$route.meta.admin && r.data.role !== 'ADMIN') this.$router.replace('/archive')
        })
        .catch(() => {})
    },
    refreshBadge() {
      if (!isLoggedIn() || this.isLoginPage) return
      maintenanceApi.get('/plans')
        .then((r) => {
          this.remindCount = (r.data || []).filter((p) => p.remindLevel === '临期' || p.remindLevel === '逾期').length
        })
        .catch(() => {})
    },
    onUserCommand(cmd) {
      if (cmd === 'logout') return this.logout()
      if (cmd === 'password') {
        this.pwdForm = { oldPassword: '', newPassword: '', confirm: '' }
        this.pwdDlg = true
      }
      if (cmd === 'profile') {
        this.profileForm = {
          realName: this.user.realName || '',
          phone: this.user.phone || '',
          email: this.user.email || '',
        }
        this.profileDlg = true
      }
    },
    saveProfile() {
      this.saving = true
      authApi.put('/profile', this.profileForm)
        .then((r) => {
          this.user = r.data
          setUser(r.data)
          ElMessage.success('个人信息已更新')
          this.profileDlg = false
        })
        .catch((e) => ElMessage.error(errMsg(e)))
        .finally(() => { this.saving = false })
    },
    changePassword() {
      const f = this.pwdForm
      if (!f.oldPassword || !f.newPassword) return ElMessage.warning('请填写原密码与新密码')
      if (f.newPassword.length < 6) return ElMessage.warning('新密码长度至少 6 位')
      if (f.newPassword !== f.confirm) return ElMessage.warning('两次输入的新密码不一致')
      this.saving = true
      authApi.post('/password', { oldPassword: f.oldPassword, newPassword: f.newPassword })
        .then((r) => {
          ElMessage.success((r.data && r.data.message) || '密码已修改')
          this.pwdDlg = false
          this.logout(true)
        })
        .catch((e) => ElMessage.error(errMsg(e)))
        .finally(() => { this.saving = false })
    },
    logout(silent) {
      clearAuth()
      this.user = {}
      this.remindCount = 0
      this.pwdDlg = false
      this.profileDlg = false
      if (!silent) ElMessage.success('已退出登录')
      this.$router.replace('/login')
    },
  },
}
</script>

<template>
  <!-- 登录页：独立全屏（不渲染侧栏与顶栏） -->
  <router-view v-if="isLoginPage" />

  <div class="layout" v-else>
    <aside class="sidebar">
      <div class="logo-area">
        <div class="logo-text">无人机维修保养与<br />健康管理平台</div>
      </div>
      <el-menu :default-active="activeMenu" class="side-menu" @select="onMenu">
        <el-menu-item-group v-for="g in groups" :key="g.title" :title="g.title">
          <el-menu-item v-for="m in g.items" :key="m.id" :index="m.id">
            <el-icon><component :is="m.icon" /></el-icon>{{ m.name }}
          </el-menu-item>
        </el-menu-item-group>
      </el-menu>
    </aside>

    <div class="main">
      <div class="topbar">
        <div class="crumb">首页 / <b>{{ currentName }}</b></div>
        <div class="top-right">
          <el-input v-model="search" placeholder="搜索设备编号（回车进入档案页）" style="width: 210px" size="small" @keyup.enter="goSearch" />
          <el-tooltip content="保养到期提醒（临期 + 逾期）" placement="bottom">
            <el-badge :value="remindCount" :hidden="remindCount === 0" class="bell">
              <el-icon><Bell /></el-icon>
            </el-badge>
          </el-tooltip>
          <el-dropdown trigger="click" @command="onUserCommand">
            <div class="user-box">
              <el-avatar :size="28" style="background: #409EFF">{{ avatarText }}</el-avatar>
              <span>{{ displayName }}</span>
              <el-tag v-if="isAdminUser" size="small" type="danger" style="margin-left: 6px">管理员</el-tag>
              <el-icon style="margin-left: 4px"><ArrowDown /></el-icon>
            </div>
            <template #dropdown>
              <el-dropdown-menu>
                <el-dropdown-item command="profile">
                  <el-icon><User /></el-icon>个人信息
                </el-dropdown-item>
                <el-dropdown-item command="password">
                  <el-icon><Lock /></el-icon>修改密码
                </el-dropdown-item>
                <el-dropdown-item command="logout" divided>
                  <el-icon><SwitchButton /></el-icon>退出登录
                </el-dropdown-item>
              </el-dropdown-menu>
            </template>
          </el-dropdown>
        </div>
      </div>

      <div class="content">
        <router-view />
      </div>
    </div>

    <!-- 个人信息 -->
    <el-dialog v-model="profileDlg" title="个人信息" width="440px">
      <el-form label-width="80px">
        <el-form-item label="账号"><b>{{ user.username }}</b></el-form-item>
        <el-form-item label="角色">
          <el-tag :type="user.role === 'ADMIN' ? 'danger' : 'primary'" size="small">{{ roleText(user.role) }}</el-tag>
        </el-form-item>
        <el-form-item label="姓名"><el-input v-model="profileForm.realName" placeholder="真实姓名" /></el-form-item>
        <el-form-item label="手机号"><el-input v-model="profileForm.phone" placeholder="选填" /></el-form-item>
        <el-form-item label="邮箱"><el-input v-model="profileForm.email" placeholder="选填" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="profileDlg = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="saveProfile">保存</el-button>
      </template>
    </el-dialog>

    <!-- 修改密码 -->
    <el-dialog v-model="pwdDlg" title="修改密码" width="440px">
      <el-form label-width="90px">
        <el-form-item label="原密码" required>
          <el-input v-model="pwdForm.oldPassword" type="password" show-password />
        </el-form-item>
        <el-form-item label="新密码" required>
          <el-input v-model="pwdForm.newPassword" type="password" show-password placeholder="至少 6 位" />
        </el-form-item>
        <el-form-item label="确认新密码" required>
          <el-input v-model="pwdForm.confirm" type="password" show-password />
        </el-form-item>
      </el-form>
      <div class="note-box">密码修改成功后需要用新密码重新登录。</div>
      <template #footer>
        <el-button @click="pwdDlg = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="changePassword">确认修改</el-button>
      </template>
    </el-dialog>
  </div>
</template>
