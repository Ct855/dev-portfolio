<script>
import { ElMessage } from 'element-plus'
import { authApi } from '../api'
import { setAuth } from '../auth'
import { errMsg } from '../utils'

export default {
  name: 'LoginView',
  data() {
    return {
      tab: 'login',
      loading: false,
      loginForm: { username: '', password: '' },
      regForm: { username: '', realName: '', password: '', confirm: '', phone: '', email: '' },
    }
  },
  methods: {
    afterLogin(data) {
      setAuth(data.token, data.user)
      const name = (data.user && (data.user.realName || data.user.username)) || ''
      ElMessage.success('欢迎，' + name)
      const redirect = this.$route.query.redirect
      const to = typeof redirect === 'string' && redirect.startsWith('/') ? redirect : '/archive'
      this.$router.replace(to).catch(() => {})
    },
    submitLogin() {
      const { username, password } = this.loginForm
      if (!username || !password) return ElMessage.warning('请输入账号和密码')
      this.loading = true
      authApi.post('/login', { username, password })
        .then((r) => this.afterLogin(r.data))
        .catch((e) => ElMessage.error(errMsg(e)))
        .finally(() => { this.loading = false })
    },
    submitRegister() {
      const f = this.regForm
      if (!f.username || !f.password) return ElMessage.warning('请填写账号与密码')
      if (!/^[A-Za-z0-9_]{3,20}$/.test(f.username)) return ElMessage.warning('账号需为 3~20 位字母、数字或下划线')
      if (f.password.length < 6) return ElMessage.warning('密码长度至少 6 位')
      if (f.password !== f.confirm) return ElMessage.warning('两次输入的密码不一致')
      this.loading = true
      authApi.post('/register', {
        username: f.username,
        password: f.password,
        realName: f.realName,
        phone: f.phone,
        email: f.email,
      })
        .then((r) => this.afterLogin(r.data))
        .catch((e) => ElMessage.error(errMsg(e)))
        .finally(() => { this.loading = false })
    },
    fillDemo(username, password) {
      this.tab = 'login'
      this.loginForm = { username, password }
    },
  },
}
</script>

<template>
  <div class="login-page">
    <div class="login-card">
      <!-- 左：品牌与能力介绍 -->
      <aside class="brand">
        <div class="brand-logo">
          <el-icon :size="30"><Promotion /></el-icon>
        </div>
        <h1>无人机维修保养<br />与健康管理平台</h1>
        <p class="brand-sub">微服务架构</p>
        <ul class="brand-points">
          <li><el-icon><Files /></el-icon>设备档案 · 飞行数据 · 保养计划</li>
          <li><el-icon><Tools /></el-icon>维修工单 · 备件库存联动</li>
          <li><el-icon><DataAnalysis /></el-icon>成本统计 · 机队健康度</li>
        </ul>
      </aside>

      <!-- 右：登录 / 注册 -->
      <section class="form-pane">
        <el-tabs v-model="tab" class="login-tabs">
          <el-tab-pane label="登录" name="login">
            <el-form label-position="top" @submit.prevent>
              <el-form-item label="账号">
                <el-input v-model="loginForm.username" size="large" placeholder="请输入账号"
                          clearable @keyup.enter="submitLogin">
                  <template #prefix><el-icon><User /></el-icon></template>
                </el-input>
              </el-form-item>
              <el-form-item label="密码">
                <el-input v-model="loginForm.password" type="password" size="large" placeholder="请输入密码"
                          show-password @keyup.enter="submitLogin">
                  <template #prefix><el-icon><Lock /></el-icon></template>
                </el-input>
              </el-form-item>
              <el-button type="primary" size="large" class="submit-btn" :loading="loading" @click="submitLogin">
                登 录
              </el-button>
            </el-form>

            <div class="demo-hint">
              <span class="demo-title">演示账号（点击填入）</span>
              <div class="demo-row">
                <el-button size="small" plain @click="fillDemo('admin', 'admin123')">admin / admin123（系统管理员）</el-button>
                <el-button size="small" plain @click="fillDemo('fleet', 'fleet123')">fleet / fleet123（机队管理员）</el-button>
                <el-button size="small" plain @click="fillDemo('engineer', 'eng123')">engineer / eng123（维修工程师）</el-button>
                <el-button size="small" plain @click="fillDemo('operator', 'op123456')">operator / op123456（操作员）</el-button>
                <el-button size="small" plain @click="fillDemo('battery', 'bat123456')">battery / bat123456（电池与备件管理员）</el-button>
              </div>
            </div>
          </el-tab-pane>

          <el-tab-pane label="注册" name="register">
            <el-form label-position="top" @submit.prevent>
              <div class="form-row">
                <el-form-item label="账号" required>
                  <el-input v-model="regForm.username" placeholder="3~20 位字母/数字/下划线" clearable />
                </el-form-item>
                <el-form-item label="真实姓名">
                  <el-input v-model="regForm.realName" placeholder="选填" clearable />
                </el-form-item>
              </div>
              <div class="form-row">
                <el-form-item label="密码" required>
                  <el-input v-model="regForm.password" type="password" placeholder="至少 6 位" show-password />
                </el-form-item>
                <el-form-item label="确认密码" required>
                  <el-input v-model="regForm.confirm" type="password" placeholder="再输一次" show-password />
                </el-form-item>
              </div>
              <div class="form-row">
                <el-form-item label="手机号">
                  <el-input v-model="regForm.phone" placeholder="选填" clearable />
                </el-form-item>
                <el-form-item label="邮箱">
                  <el-input v-model="regForm.email" placeholder="选填" clearable />
                </el-form-item>
              </div>
              <el-button type="primary" size="large" class="submit-btn" :loading="loading" @click="submitRegister">
                注 册 并 登 录
              </el-button>
              <p class="reg-note">注册后默认为「机务人员」角色，管理员权限需由系统管理员在用户管理中授予。</p>
            </el-form>
          </el-tab-pane>
        </el-tabs>
      </section>
    </div>
  </div>
</template>

<style scoped>
.login-page {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px;
  background: linear-gradient(135deg, #1f3a5f 0%, #304156 45%, #1b2b3f 100%);
}

.login-card {
  display: flex;
  width: 940px;
  max-width: 100%;
  min-height: 520px;
  background: #fff;
  border-radius: 14px;
  overflow: hidden;
  box-shadow: 0 24px 60px rgba(0, 0, 0, 0.35);
}

.brand {
  width: 400px;
  flex: 0 0 400px;
  padding: 40px 34px;
  color: #fff;
  background: linear-gradient(160deg, #304156 0%, #3d5470 100%);
  display: flex;
  flex-direction: column;
}
.brand-logo {
  width: 54px;
  height: 54px;
  border-radius: 12px;
  background: rgba(64, 158, 255, 0.9);
  display: flex;
  align-items: center;
  justify-content: center;
  margin-bottom: 22px;
}
.brand h1 {
  font-size: 22px;
  line-height: 1.5;
  margin: 0 0 8px;
  font-weight: 600;
}
.brand-sub {
  margin: 0 0 26px;
  font-size: 13px;
  color: rgba(255, 255, 255, 0.62);
  letter-spacing: 1px;
}
.brand-points {
  list-style: none;
  padding: 0;
  margin: 0;
  flex: 1;
}
.brand-points li {
  display: flex;
  align-items: center;
  gap: 10px;
  font-size: 13.5px;
  color: rgba(255, 255, 255, 0.85);
  padding: 9px 0;
}
.brand-points li .el-icon {
  color: #409eff;
}
.brand-foot {
  font-size: 12px;
  color: rgba(255, 255, 255, 0.45);
  border-top: 1px solid rgba(255, 255, 255, 0.12);
  padding-top: 16px;
}

.form-pane {
  flex: 1;
  padding: 26px 40px 30px;
  display: flex;
  flex-direction: column;
  justify-content: center;
}
.login-tabs :deep(.el-tabs__header) {
  margin-bottom: 18px;
}
.login-tabs :deep(.el-tabs__item) {
  font-size: 16px;
  font-weight: 600;
}
.submit-btn {
  width: 100%;
  margin-top: 4px;
  letter-spacing: 4px;
}
.form-row {
  display: flex;
  gap: 14px;
}
.form-row > * {
  flex: 1;
  min-width: 0;
}
.demo-hint {
  margin-top: 22px;
  padding-top: 16px;
  border-top: 1px dashed #e4e7ed;
}
.demo-title {
  font-size: 12px;
  color: #909399;
  display: block;
  margin-bottom: 8px;
}
.demo-row {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}
.reg-note {
  margin: 14px 0 0;
  font-size: 12px;
  line-height: 1.6;
  color: #909399;
}

@media (max-width: 820px) {
  .brand {
    display: none;
  }
  .login-card {
    width: 460px;
  }
}
</style>
