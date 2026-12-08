<script>
import { ElMessage, ElMessageBox } from 'element-plus'
import { authApi } from '../api'
import { getUser, roleText, setUser, ROLE_LABEL } from '../auth'
import { errMsg } from '../utils'

export default {
  name: 'UsersView',
  data() {
    return {
      list: [],
      stats: { total: 0, admin: 0, user: 0, enabled: 0, disabled: 0 },
      keyword: '',
      loading: false,
      me: getUser() || {},
      ROLE_LABEL,
    }
  },
  computed: {
    meId() {
      return this.me && this.me.id
    },
  },
  mounted() {
    this.load()
  },
  methods: {
    roleText,
    statusType(s) {
      return s === '启用' ? 'success' : 'info'
    },
    roleType(r) {
      return r === 'ADMIN' ? 'danger' : 'primary'
    },
    isSelf(row) {
      return !!this.meId && row.id === this.meId
    },
    load() {
      this.loading = true
      authApi.get('/users', { params: { keyword: this.keyword } })
        .then((r) => { this.list = r.data })
        .catch((e) => ElMessage.error(errMsg(e)))
        .finally(() => { this.loading = false })
      authApi.get('/stats')
        .then((r) => { this.stats = r.data })
        .catch(() => {})
    },
    toggleStatus(row) {
      const target = row.status === '启用' ? '停用' : '启用'
      const verb = target === '停用' ? '停用' : '启用'
      ElMessageBox.confirm(`确定${verb}账号「${row.username}」吗？` + (target === '停用' ? '停用后将无法登录。' : ''), '确认操作', {
        type: 'warning',
      }).then(() => {
        authApi.put('/users/' + row.id + '/status', null, { params: { status: target } })
          .then(() => { ElMessage.success(`已${verb} ${row.username}`); this.load() })
          .catch((e) => ElMessage.error(errMsg(e)))
      }).catch(() => {})
    },
    changeRole(row, role) {
      if (!role || role === row.role) return
      const verb = '角色改为「' + (ROLE_LABEL[role] || role) + '」'
      ElMessageBox.confirm(`确定将「${row.username}」${verb}吗？`, '变更角色', { type: 'warning' })
        .then(() => {
          authApi.put('/users/' + row.id + '/role', null, { params: { role } })
            .then(() => { ElMessage.success(`已将 ${row.username} ${verb}`); this.load() })
            .catch((e) => ElMessage.error(errMsg(e)))
        }).catch(() => {})
    },
    remove(row) {
      ElMessageBox.confirm(`确定删除账号「${row.username}」吗？删除后不可恢复。`, '危险操作', {
        type: 'error',
        confirmButtonText: '确认删除',
        confirmButtonClass: 'el-button--danger',
      }).then(() => {
        authApi.delete('/users/' + row.id)
          .then((r) => { ElMessage.success((r.data && r.data.message) || '已删除'); this.load() })
          .catch((e) => ElMessage.error(errMsg(e)))
      }).catch(() => {})
    },
    refreshMe() {
      authApi.get('/me')
        .then((r) => { this.me = r.data; setUser(r.data) })
        .catch(() => {})
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>用户管理</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="用户总数" :value="stats.total" unit="个" :sub="'启用 ' + stats.enabled + ' · 停用 ' + stats.disabled" tone="blue" />
      <stat-card title="系统管理员" :value="stats.admin" unit="个" sub="可管理用户与角色" tone="red" />
      <stat-card title="机务人员" :value="stats.user" unit="个" sub="默认注册角色" tone="green" />
      <stat-card title="当前登录" :value="(me.realName || me.username)" :sub="roleText(me.role)" tone="purple" />
    </div>

    <div class="card">
      <div class="sec-title">账号台账<span class="sec-note">注册即入册；停用后无法登录，删除不可恢复</span></div>
      <div class="toolbar">
        <el-input v-model="keyword" placeholder="账号 / 姓名搜索" clearable style="width: 220px"
                  @keyup.enter="load" @clear="load" />
        <el-button type="primary" @click="load">查询</el-button>
        <span class="spacer"></span>
        <el-button @click="refreshMe">刷新我的信息</el-button>
      </div>

      <el-table :data="list" border stripe v-loading="loading">
        <el-table-column prop="id" label="ID" width="66" align="center" />
        <el-table-column prop="username" label="账号" width="140">
          <template #default="{ row }">
            <b>{{ row.username }}</b>
            <el-tag v-if="isSelf(row)" size="small" type="success" style="margin-left: 6px">本人</el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="realName" label="姓名" width="110" />
        <el-table-column label="角色" width="118" align="center">
          <template #default="{ row }">
            <el-tag :type="roleType(row.role)" size="small">{{ roleText(row.role) }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="状态" width="90" align="center">
          <template #default="{ row }">
            <el-tag :type="statusType(row.status)" size="small">{{ row.status }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="phone" label="手机号" width="130">
          <template #default="{ row }">{{ row.phone || '—' }}</template>
        </el-table-column>
        <el-table-column prop="email" label="邮箱" width="180" show-overflow-tooltip>
          <template #default="{ row }">{{ row.email || '—' }}</template>
        </el-table-column>
        <el-table-column prop="createdAt" label="注册时间" width="165" />
        <el-table-column prop="lastLoginAt" label="最后登录" width="165">
          <template #default="{ row }">
            <span :class="row.lastLoginAt ? '' : 'muted'">{{ row.lastLoginAt || '从未登录' }}</span>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="250" fixed="right">
          <template #default="{ row }">
            <template v-if="!isSelf(row)">
              <el-button link :type="row.status === '启用' ? 'warning' : 'success'" size="small" @click="toggleStatus(row)">
                {{ row.status === '启用' ? '停用' : '启用' }}
              </el-button>
              <el-select :model-value="row.role" size="small" style="width: 132px" :disabled="row.id === me.id"
                         @change="(v) => changeRole(row, v)">
                <el-option v-for="(label, value) in ROLE_LABEL" :key="value" :label="label" :value="value" />
              </el-select>
              <el-button link type="danger" size="small" @click="remove(row)">删除</el-button>
            </template>
            <span v-else class="muted">不能操作自己</span>
          </template>
        </el-table-column>
      </el-table>

      <el-alert type="info" show-icon :closable="false" style="margin-top: 14px"
        title="系统至少保留一个启用的管理员；停用/降级/删除自己会被拒绝（后端兜底校验，非仅前端限制）。" />
    </div>
  </div>
</template>
