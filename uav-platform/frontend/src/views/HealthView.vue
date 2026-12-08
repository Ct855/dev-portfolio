<script>
import { ElMessage } from 'element-plus'
import { archiveApi, maintenanceApi, batteryApi, costApi } from '../api'
import { tag, dAgo, today, num, r1, errMsg } from '../utils'

export default {
  name: 'HealthView',
  data() {
    return { list: [], drones: [], faults: [], plans: [], batteries: [], range: [dAgo(90), today()] }
  },
  computed: {
    latest() { return this.list.length ? this.list[0] : null },
    gradeTone() {
      if (!this.latest) return 'gray'
      return { 优: 'green', 良: 'blue', 关注: 'orange', 差: 'red' }[this.latest.grade] || 'gray'
    },
    avgSoh() {
      const a = this.batteries.filter((b) => b.soh != null)
      return a.length ? a.reduce((s, b) => s + b.soh, 0) / a.length : 100
    },
    /* 单机评分：档案20% + 保养30% + 故障25% + 电池25% */
    perDrone() {
      return this.drones.map((d) => {
        const f = this.faults.filter((x) => x.droneCode === d.code)
        const fp = this.plans.filter((p) => p.droneCode === d.code)
        const overdue = fp.filter((p) => p.remindLevel === '逾期').length
        const near = fp.filter((p) => p.remindLevel === '临期').length
        const archive = 20 * (1 - Math.min(1, num(d.repairCount) / 6))
        const maint = 30 * (1 - Math.min(1, (overdue * 2 + near) / Math.max(3, fp.length * 2)))
        const fault = 25 * (1 - Math.min(1, f.length / 4))
        const battery = 25 * this.avgSoh / 100
        const score = r1(archive + maint + fault + battery)
        const grade = score >= 90 ? '优' : score >= 80 ? '良' : score >= 65 ? '关注' : '差'
        let advice = '正常使用'
        if (overdue > 0) advice = '尽快完成保养（有逾期项）'
        else if (f.length >= 3) advice = '重点跟踪动力系统故障'
        else if (score < 65) advice = '建议停飞检修'
        else if (d.status === '停飞') advice = '待年检合格后恢复飞行'
        return {
          code: d.code, score, archive: r1(archive), maint: r1(maint), fault: r1(fault), battery: r1(battery),
          grade, advice, gradeType: { 优: 'success', 良: 'primary', 关注: 'warning', 差: 'danger' }[grade],
        }
      }).sort((a, b) => b.score - a.score)
    },
    scoreItems() {
      return this.perDrone.map((d) => ({
        label: d.code, pct: d.score, text: '健康评分 ' + d.score,
        color: { 优: '#67C23A', 良: '#409EFF', 关注: '#E6A23C', 差: '#F56C6C' }[d.grade],
      }))
    },
    avgPerDrone() {
      return this.perDrone.length ? r1(this.perDrone.reduce((s, d) => s + d.score, 0) / this.perDrone.length) : '—'
    },
    maxPerDrone() { return this.perDrone.length ? this.perDrone[0].score : '—' },
    minPerDrone() { return this.perDrone.length ? this.perDrone[this.perDrone.length - 1].score : '—' },
  },
  mounted() {
    this.load()
    archiveApi.get('/drones').then((r) => { this.drones = r.data }).catch(() => {})
    // 故障台账归属维保计划服务，档案服务已无 /faults
    maintenanceApi.get('/faults').then((r) => { this.faults = r.data }).catch(() => {})
    maintenanceApi.get('/plans').then((r) => { this.plans = r.data }).catch(() => {})
    batteryApi.get('/batteries').then((r) => { this.batteries = r.data }).catch(() => {})
  },
  methods: {
    tag,
    load() {
      costApi.get('/assessments').then((r) => { this.list = r.data }).catch(() => {})
    },
    // 机队评估：后端三路远程指标（档案 + 维保 + 电池）
    assess() {
      if (!this.range || this.range.length !== 2) return ElMessage.warning('请选择统计区间')
      costApi.post('/assessments/fleet', null, { params: { from: this.range[0], to: this.range[1] } }).then((r) => {
        ElMessage.success('评估完成：机队健康度 ' + r.data.score + ' 分（' + r.data.grade + '）')
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    // 导出健康度报表（真实 CSV 文件）
    exportCsv(row) {
      costApi.get('/assessments/' + row.id + '/export.csv', { responseType: 'blob' }).then((r) => {
        const url = URL.createObjectURL(new Blob([r.data], { type: 'text/csv;charset=utf-8' }))
        const a = document.createElement('a')
        a.href = url
        a.download = 'fleet-health-' + row.id + '-' + row.assessedAt + '.csv'
        document.body.appendChild(a)
        a.click()
        document.body.removeChild(a)
        URL.revokeObjectURL(url)
        ElMessage.success('报表已下载')
        this.load()
      }).catch(async (e) => {
        // blob 请求出错时后端返回的是 JSON 流，解码出真实原因
        let msg = errMsg(e)
        const data = e && e.response && e.response.data
        if (data instanceof Blob) {
          try { const t = await data.text(); msg = JSON.parse(t).message || t } catch { /* 保留原提示 */ }
        }
        ElMessage.error(msg)
      })
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>健康度报表</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="机队评分" :value="latest ? latest.score : '—'" unit="分" :sub="'等级 ' + (latest ? latest.grade : '—')" tone="blue" />
      <stat-card title="健康等级" :value="latest ? latest.grade : '—'" sub="优≥90 良80-89 关注65-79 差&lt;65" :tone="gradeTone" />
      <stat-card title="评估次数" :value="list.length" unit="次" sub="历史累计" tone="purple" />
      <stat-card title="平均分机评分" :value="avgPerDrone" unit="分" :sub="'最高 ' + maxPerDrone + ' / 最低 ' + minPerDrone" tone="gray" />
    </div>

    <div class="card">
      <div class="sec-title">机队健康度评估<span class="sec-note">跨服务读取：档案指标 + 维保指标 + 电池 SOH</span></div>
      <div class="toolbar">
        <el-date-picker v-model="range" type="daterange" value-format="YYYY-MM-DD" start-placeholder="开始" end-placeholder="结束" />
        <el-button v-if="$can('costAll')" type="primary" @click="assess">机队健康度评估（三路跨服务）</el-button>
      </div>
      <div class="note-box" v-if="latest">
        <b>评分构成：</b>{{ latest.detail }}
      </div>
    </div>

    <div class="card" v-if="perDrone.length">
      <div class="sec-title">单机健康评分 <span class="sec-note">按分项权重实时计算（档案/保养/故障/电池）</span></div>
      <h-bar-chart :items="scoreItems" :width="170" />
      <el-table :data="perDrone" border stripe style="margin-top: 14px">
        <el-table-column prop="code" label="无人机编号" width="140" />
        <el-table-column prop="score" label="综合评分" width="100" align="center" />
        <el-table-column prop="archive" label="档案(20%)" width="100" align="center" />
        <el-table-column prop="maint" label="保养(30%)" width="100" align="center" />
        <el-table-column prop="fault" label="故障(25%)" width="100" align="center" />
        <el-table-column prop="battery" label="电池(25%)" width="100" align="center" />
        <el-table-column label="风险等级" width="100" align="center">
          <template #default="{ row }"><el-tag :type="row.gradeType" size="small">{{ row.grade }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="advice" label="建议措施" />
      </el-table>
    </div>

    <div class="card">
      <div class="sec-title">评估历史</div>
      <el-table :data="list" border stripe>
        <el-table-column prop="assessedAt" label="评估时间" width="115" />
        <el-table-column prop="period" label="统计区间" width="180" />
        <el-table-column prop="score" label="评分" width="85" align="center" />
        <el-table-column label="等级" width="90" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.grade)" size="small">{{ row.grade }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="detail" label="构成明细" show-overflow-tooltip />
        <el-table-column label="操作" width="110" align="center">
          <template #default="{ row }">
            <el-button v-if="$can('costAll') && row.status !== '已导出'" link type="primary" size="small" @click="exportCsv(row)">导出报表</el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>
  </div>
</template>