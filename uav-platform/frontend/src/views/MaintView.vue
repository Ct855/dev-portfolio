<script>
import { ElMessage } from 'element-plus'
import { archiveApi, maintenanceApi } from '../api'
import { tag, num, errMsg } from '../utils'
import { roleText } from '../auth'

export default {
  name: 'MaintView',
  data() {
    return {
      dlgPlan: false,
      planForm: { droneCode: '', level: '一级', calendarIntervalDays: 90, hoursInterval: 50, lastDoneAt: '' },
      droneOptions: [], list: [], filter: 'all', notices: [], unread: 0 }
  },
  computed: {
    filtered() {
      if (this.filter === 'all') return this.list
      const lv = { near: '临期', over: '逾期', normal: '正常' }[this.filter]
      return this.list.filter((p) => p.remindLevel === lv)
    },
    // 双门限进度：飞行小时消耗% / 日历消耗%
    dualFiltered() {
      const dual = this.list.map((p) => {
        const hi = Math.max(1, num(p.hoursInterval))
        const hl = num(p.remainingHours)
        const hourPct = Math.min(100, Math.max(0, Math.round((hi - hl) / hi * 100)))
        const ci = Math.max(1, num(p.calendarIntervalDays))
        const cl = num(p.remainingDays)
        const calPct = Math.min(100, Math.max(0, Math.round((ci - cl) / ci * 100)))
        const color = p.remindLevel === '逾期' ? '#F56C6C' : p.remindLevel === '临期' ? '#E6A23C' : '#67C23A'
        return {
          id: p.id, code: p.droneCode, level: p.level, remind: p.remindLevel, last: p.lastDoneAt,
          hourPct, calPct, color,
          hourText: '剩余 ' + hl + 'h / 间隔 ' + hi + 'h',
          calText: '剩余 ' + cl + ' 天 / 间隔 ' + ci + ' 天',
        }
      })
      if (this.filter === 'all') return dual
      const lv = { near: '临期', over: '逾期', normal: '正常' }[this.filter]
      return dual.filter((d) => d.remind === lv)
    },
  },
  mounted() { this.load(); this.loadNotices() },
  methods: {
    /** 打开新增计划弹窗：设备下拉来自档案服务 */
    openPlan() {
      this.planForm = { droneCode: '', level: '一级', calendarIntervalDays: 90, hoursInterval: 50, lastDoneAt: '' }
      this.dlgPlan = true
      archiveApi.get('/drones').then((r) => {
        this.droneOptions = (r.data || []).filter((d) => d.status !== '报废')
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    savePlan() {
      if (!this.planForm.droneCode) return ElMessage.warning('请选择无人机')
      const body = { ...this.planForm }
      if (!body.lastDoneAt) delete body.lastDoneAt
      maintenanceApi.post('/plans', body)
        .then((r) => {
          ElMessage.success('已新增计划：' + r.data.droneCode + ' · ' + r.data.level)
          this.dlgPlan = false
          this.load()
        })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 通知指定角色接手（跨身份交接，不用切换账号） */
    notifyRole(role, title, content, droneCode) {
      maintenanceApi.post('/notices/notify', null, { params: { role, title, content, droneCode } })
        .then(() => ElMessage.success('已通知' + roleText(role)))
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    tag,
    cnt(s) { return this.list.filter((p) => p.remindLevel === s).length },
    loadNotices() {
      maintenanceApi.get('/notices').then((r) => {
        this.notices = r.data
        this.unread = r.data.filter((x) => !x.readFlag).length
      }).catch(() => {})
    },
    readNotice(n) {
      maintenanceApi.post('/notices/' + n.id + '/read').then(() => this.loadNotices())
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    load() {
      maintenanceApi.get('/plans').then((r) => { this.list = r.data }).catch((e) => ElMessage.error(errMsg(e)))
    },
    recalc() {
      maintenanceApi.post('/plans/recalc', null, { params: { droneCode: '' } }).then((r) => {
        ElMessage.success(r.data.message + '（共 ' + r.data.recalculated + ' 项）')
        this.load()
        window.dispatchEvent(new CustomEvent('refresh-badge'))
      }).catch((e) => ElMessage.error(errMsg(e)))
      this.loadNotices()
    },
    /** 计划状态流转：confirm 确认 / defer 延期7天 / complete 登记完成 */
    planAct(row, action, params) {
      maintenanceApi.post('/plans/' + row.id + '/' + action, null, { params })
        .then(() => { ElMessage.success(row.droneCode + ' ' + row.level + '保养：' + action + ' 成功'); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    toOrder(row) {
      maintenanceApi.post('/plans/' + row.id + '/to-order').then((r) => {
        ElMessage.success('已生成保养工单 ' + r.data.orderNo + '，到「维修工单」页查看')
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>保养计划</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="保养项目" :value="list.length" unit="项" sub="双门限周期管控" tone="blue" />
      <stat-card title="正常" :value="cnt('正常')" unit="项" sub="按计划执行中" tone="green" />
      <stat-card title="临期" :value="cnt('临期')" unit="项" sub="剩余 ≤7 天 或 ≤10 h 到期" tone="orange" />
      <stat-card title="逾期" :value="cnt('逾期')" unit="项" sub="已超期，建议转工单" tone="red" />
    </div>

    <div class="card">
      <div class="toolbar">
        <el-radio-group v-model="filter">
          <el-radio-button value="all">全部({{ list.length }})</el-radio-button>
          <el-radio-button value="normal">正常({{ cnt('正常') }})</el-radio-button>
          <el-radio-button value="near">临期({{ cnt('临期') }})</el-radio-button>
          <el-radio-button value="over">逾期({{ cnt('逾期') }})</el-radio-button>
        </el-radio-group>
        <el-button v-if="$can('planWrite')" type="primary" @click="openPlan">新增保养计划</el-button>
      <el-button type="primary" @click="recalc">重新计算保养周期</el-button>
        <div class="spacer"></div>
        <span class="muted">门限规则：日历天数与飞行小时先到为准（重算将远程读取档案累计小时）</span>
      </div>

      <div class="sec-title">保养到期双门限进度 <span class="sec-note">每条计划两条进度：飞行小时消耗 / 日历消耗，先到者触发保养</span></div>
      <div class="dual-row" v-for="d in dualFiltered" :key="d.id">
        <div class="dual-head">
          <b>{{ d.code }}</b>
          <el-tag size="small">{{ d.level }}</el-tag>
          <el-tag :type="tag(d.remind)" size="small">{{ d.remind }}</el-tag>
          <span class="muted">上次保养：{{ d.last || '—' }}</span>
        </div>
        <div class="dual-bars">
          <div class="dual-line">
            <div class="dual-tag">飞行小时</div>
            <el-progress :percentage="d.hourPct" :color="d.color" :stroke-width="10" :show-text="false" style="flex: 1" />
            <div class="dual-pct" :style="{ color: d.color }">{{ d.hourPct }}%</div>
            <div class="muted" style="width: 190px">{{ d.hourText }}</div>
          </div>
          <div class="dual-line">
            <div class="dual-tag">日历天数</div>
            <el-progress :percentage="d.calPct" :color="d.color" :stroke-width="10" :show-text="false" style="flex: 1" />
            <div class="dual-pct" :style="{ color: d.color }">{{ d.calPct }}%</div>
            <div class="muted" style="width: 190px">{{ d.calText }}</div>
          </div>
        </div>
      </div>
    </div>

    <div class="card">
      <div class="sec-title">保养计划明细</div>
      <el-table :data="filtered" border stripe>
        <el-table-column prop="id" label="计划号" width="85" />
        <el-table-column prop="droneCode" label="无人机编号" width="125" />
        <el-table-column label="保养级别" width="100" align="center">
          <template #default="{ row }"><el-tag size="small">{{ row.level }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="calendarIntervalDays" label="日历间隔(天)" width="110" align="center" />
        <el-table-column prop="hoursInterval" label="小时间隔" width="90" align="center" />
        <el-table-column prop="lastDoneAt" label="上次保养" width="115" />
        <el-table-column prop="nextDueAt" label="下次到期" width="115" />
        <el-table-column label="剩余天数" width="100" align="center">
          <template #default="{ row }">
            <span :style="row.remindLevel === '逾期' ? 'color:#F56C6C;font-weight:700' : ''">{{ row.remainingDays }}</span>
          </template>
        </el-table-column>
        <el-table-column prop="remainingHours" label="剩余小时" width="95" align="center" />
        <el-table-column label="计划状态" width="105" align="center">
          <template #default="{ row }">
            <el-tag size="small" :type="row.status === '已完成' ? 'success' : (row.status === '已延期' ? 'warning' : (row.status === '已转工单' ? 'primary' : 'info'))">{{ row.status }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="提醒级别" width="95" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.remindLevel)" size="small">{{ row.remindLevel }}</el-tag></template>
        </el-table-column>
        <el-table-column label="操作" width="265" fixed="right">
          <template #default="{ row }">
            <!-- 临期/逾期：主操作「确认提醒」+ 更多里的延期/转工单 -->
            <template v-if="row.status === '临期' || row.status === '逾期'">
              <el-button link type="warning" size="small" @click="planAct(row, 'confirm', {})">确认提醒</el-button>
              <el-dropdown trigger="click" style="margin-left: 8px">
                <el-button link type="primary" size="small">更多</el-button>
                <template #dropdown>
                  <el-dropdown-menu>
                    <el-dropdown-item @click="planAct(row, 'defer', { days: 7 })">延期 7 天</el-dropdown-item>
                    <el-dropdown-item divided @click="toOrder(row)">转维修工单</el-dropdown-item>
                  </el-dropdown-menu>
                </template>
              </el-dropdown>
            </template>
            <!-- 已确认：主操作「转工单」，更多里延期/直接登记完成 -->
            <template v-else-if="row.status === '已确认'">
              <el-button link type="primary" size="small" @click="toOrder(row)">转维修工单</el-button>
              <el-dropdown trigger="click" style="margin-left: 8px">
                <el-button link type="info" size="small">更多</el-button>
                <template #dropdown>
                  <el-dropdown-menu>
                    <el-dropdown-item @click="planAct(row, 'defer', { days: 7 })">延期 7 天</el-dropdown-item>
                    <el-dropdown-item divided @click="planAct(row, 'complete', {})">直接登记完成</el-dropdown-item>
                  </el-dropdown-menu>
                </template>
              </el-dropdown>
            </template>
            <!-- 已延期：主操作「登记完成」，更多里转工单 -->
            <template v-else-if="row.status === '已延期'">
              <el-button link type="success" size="small" @click="planAct(row, 'complete', {})">登记完成</el-button>
              <el-button link type="primary" size="small" @click="toOrder(row)">转维修工单</el-button>
            </template>
            <!-- 已转工单：按角色给「去工单处理」或「通知维修工程师」 -->
            <template v-else-if="row.status === '已转工单'">
              <el-button v-if="['ENGINEER', 'ADMIN'].includes($role())" link type="primary" size="small" @click="$router.push('/wo')">去工单处理</el-button>
              <el-button v-else link type="warning" size="small"
                         @click="notifyRole('ENGINEER', '保养计划待处理', '计划 #' + row.id + '（' + row.droneCode + '）已转工单，请维修工程师到维修工单处理', row.droneCode)">通知维修工程师</el-button>
            </template>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <div class="card">
      <div class="sec-title">站内信提醒<span class="sec-note">定时重算 / 报废预警 / 到期提醒（未读 {{ unread }} 条）</span></div>
      <el-table :data="notices" border stripe size="small" max-height="260">
        <el-table-column prop="createdAt" label="日期" width="110" />
        <el-table-column prop="level" label="类型" width="110" align="center">
          <template #default="{ row }"><el-tag size="small" :type="tag(row.level)">{{ row.level }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="title" label="标题" width="200" show-overflow-tooltip />
        <el-table-column prop="content" label="内容" show-overflow-tooltip />
        <el-table-column label="状态" width="100" align="center">
          <template #default="{ row }">
            <el-tag v-if="row.readFlag" size="small" type="info">已读</el-tag>
            <el-button v-else link type="primary" size="small" @click="readNotice(row)">标记已读</el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="dlgPlan" title="新增保养计划" width="480px">
      <el-form label-width="110px">
        <el-form-item label="无人机" required>
          <el-select v-model="planForm.droneCode" filterable placeholder="选择设备" style="width: 100%">
            <el-option v-for="d in droneOptions" :key="d.code" :value="d.code" :label="d.code + ' · ' + d.model" />
          </el-select>
        </el-form-item>
        <el-form-item label="保养级别">
          <el-select v-model="planForm.level" style="width: 100%">
            <el-option label="一级（默认 90 天 / 50 h）" value="一级" />
            <el-option label="二级（默认 180 天 / 100 h）" value="二级" />
            <el-option label="三级" value="三级" />
          </el-select>
        </el-form-item>
        <el-form-item label="日历间隔(天)">
          <el-input-number v-model="planForm.calendarIntervalDays" :min="1" :step="30" style="width: 100%" />
        </el-form-item>
        <el-form-item label="飞行小时间隔">
          <el-input-number v-model="planForm.hoursInterval" :min="1" :step="10" style="width: 100%" />
        </el-form-item>
        <el-form-item label="上次保养日期">
          <el-date-picker v-model="planForm.lastDoneAt" type="date" value-format="YYYY-MM-DD" placeholder="留空 = 今天" style="width: 100%" />
        </el-form-item>
      </el-form>
      <div class="note-box">同设备同级别只能有一条计划；新设备建档后需在这里手动新增计划，重算只更新已有计划的余量。</div>
      <template #footer>
        <el-button @click="dlgPlan = false">取消</el-button>
        <el-button type="primary" @click="savePlan">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>