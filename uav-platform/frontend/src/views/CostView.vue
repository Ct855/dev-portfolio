<script>
import { ElMessage } from 'element-plus'
import { archiveApi, costApi } from '../api'
import { money, dAgo, today, num, errMsg } from '../utils'

export default {
  name: 'CostView',
  data() {
    return { list: [], drones: [], agg: null, range: [dAgo(90), today()] }
  },
  computed: {
    total() { return this.list.reduce((s, c) => s + num(c.amount), 0) },
    monthMap() {
      const m = {}
      this.list.forEach((c) => {
        const k = (c.occurredAt || '').slice(0, 7)
        if (k) m[k] = (m[k] || 0) + num(c.amount)
      })
      return m
    },
    monthLabels() { return Object.keys(this.monthMap).sort().map((k) => k.slice(5) + '月') },
    monthValues() { return Object.keys(this.monthMap).sort().map((k) => Math.round(this.monthMap[k])) },
    costItems() {
      const types = [['人工', '#409EFF'], ['配件', '#8e6bd8'], ['保险', '#67C23A'], ['年检', '#E6A23C']]
      const vals = types.map(([t]) => this.sumMoney(t))
      const max = Math.max(1, ...vals)
      return types.map(([t, color], i) => ({
        label: t, pct: Math.round(vals[i] / max * 100), color, text: t + ' ' + money(vals[i]) + ' 元',
      }))
    },
    /* 单机全寿命成本 = 购置 + 人工 + 配件 + 保险年检 */
    perDrone() {
      return this.drones.map((d) => {
        const cs = this.list.filter((c) => c.droneCode === d.code)
        const by = (t) => cs.filter((c) => c.type === t).reduce((s, c) => s + num(c.amount), 0)
        const purchase = num(d.purchasePrice)
        const labor = by('人工')
        const parts = by('配件')
        const ins = by('保险') + by('年检')
        return { code: d.code, purchase, labor, parts, ins, total: purchase + labor + parts + ins }
      })
    },
  },
  mounted() { this.load() },
  watch: {
    // 统计区间变化时按区间重新取台账
    range() { this.load() },
  },
  methods: {
    money,
    sumMoney(t) { return this.list.filter((c) => c.type === t).reduce((s, c) => s + num(c.amount), 0) },
    load() {
      const params = (this.range && this.range.length === 2)
        ? { from: this.range[0], to: this.range[1] } : {}
      costApi.get('/costs', { params }).then((r) => { this.list = r.data }).catch((e) => ElMessage.error(errMsg(e)))
      archiveApi.get('/drones').then((r) => { this.drones = r.data }).catch(() => {})
    },
    // 费用归集：后端远程取 维保计划（已关闭工单）+ 档案（指标）
    aggregate() {
      if (!this.range || this.range.length !== 2) return ElMessage.warning('请选择统计区间')
      costApi.post('/costs/aggregate', null, { params: { from: this.range[0], to: this.range[1] } }).then((r) => {
        this.agg = r.data
        ElMessage({ message: '归集完成：' + r.data.message, type: 'success', duration: 5000 })
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    exp() {
      costApi.get('/export', { responseType: 'blob' }).then((r) => {
        const url = URL.createObjectURL(new Blob([r.data], { type: 'text/csv;charset=utf-8' }))
        const a = document.createElement('a')
        a.href = url
        a.download = 'cost-ledger-' + (this.range ? this.range.join('_') : 'all') + '.csv'
        document.body.appendChild(a)
        a.click()
        document.body.removeChild(a)
        URL.revokeObjectURL(url)
        ElMessage.success('台账已下载')
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>成本统计</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="台账累计" :value="money(total)" unit="元" :sub="'共 ' + list.length + ' 笔（' + (range ? range[0] + ' ~ ' + range[1] : '全部') + '）'" tone="blue" />
      <stat-card title="人工费" :value="money(sumMoney('人工'))" unit="元" sub="区间内 · 实际工时 × 单价" tone="purple" />
      <stat-card title="配件费" :value="money(sumMoney('配件'))" unit="元" sub="区间内 · 出库金额归集" tone="orange" />
      <stat-card title="保险年检" :value="money(sumMoney('保险') + sumMoney('年检'))" unit="元" sub="区间内 · 保费与年检费用" tone="green" />
    </div>

    <div class="toolbar">
      <el-button v-if="$can('costAll')" type="primary" @click="aggregate">费用归集</el-button>
      <div class="spacer"></div>
      <el-button v-if="$can('costAll')" @click="exp">导出成本台账</el-button>
    </div>

    <div class="split" v-if="list.length">
      <div class="card half">
        <div class="sec-title">月度维保费用趋势 <span class="sec-note">单位：元（按发生日期实时汇总）</span></div>
        <bar-chart :labels="monthLabels" :values="monthValues" :height="210" />
      </div>
      <div class="card half">
        <div class="sec-title">维修费用构成 <span class="sec-note">单位：元</span></div>
        <h-bar-chart :items="costItems" :width="170" />
        <div class="note-box">全寿命成本 = 购置成本 + 维保费用（人工+配件）+ 保险年检（成本统计服务汇总工单/库存/档案各服务数据）。</div>
      </div>
    </div>

    <div class="card" v-if="agg">
      <div class="sec-title">最近归集结果<span class="sec-note">{{ agg.statisticPeriod }}</span></div>
      <div class="stat-grid">
        <stat-card title="已关闭工单" :value="agg.closedOrders" unit="单" tone="blue" />
        <stat-card title="归集人工" :value="money(agg.laborCost)" unit="元" tone="green" />
        <stat-card title="归集配件" :value="money(agg.partsCost)" unit="元" tone="purple" />
        <stat-card title="机队购置" :value="money(agg.totalPurchase)" unit="元" tone="orange" />
        <stat-card title="全寿命成本" :value="money(agg.fleetLifecycleCost)" unit="元" sub="购置+维保+保险年检" tone="red" />
      </div>
    </div>

    <div class="card">
      <div class="sec-title">费用归集<span class="sec-note">远程协作：维保计划（已关闭工单）+ 档案（指标）</span></div>
      <div class="toolbar">
        <el-date-picker v-model="range" type="daterange" value-format="YYYY-MM-DD" start-placeholder="开始" end-placeholder="结束" />
        <el-button v-if="$can('costAll')" type="primary" @click="aggregate">费用归集（跨服务）</el-button>
      </div>
    </div>

    <div class="card">
      <div class="sec-title">单机全寿命成本 <span class="sec-note">单位：元（购置来自档案服务，费用来自台账实时汇总）</span></div>
      <el-table :data="perDrone" border stripe>
        <el-table-column prop="code" label="无人机编号" width="140" />
        <el-table-column label="购置成本" width="120" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.purchase) }}</span></template>
        </el-table-column>
        <el-table-column label="维修费用(人工)" width="140" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.labor) }}</span></template>
        </el-table-column>
        <el-table-column label="配件费用" width="120" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.parts) }}</span></template>
        </el-table-column>
        <el-table-column label="保险年检" width="120" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.ins) }}</span></template>
        </el-table-column>
        <el-table-column label="全寿命成本合计" width="160" align="right">
          <template #default="{ row }"><span class="money" style="color: #1f2d3d">{{ money(row.total) }}</span></template>
        </el-table-column>
      </el-table>
      <div class="note-box">维保费用 = 人工 + 配件；全寿命成本 = 购置成本 + 维保费用 + 保险年检（成本统计服务汇总工单/库存/档案各服务数据）。</div>
    </div>

    <div class="card">
      <div class="sec-title">成本台账<span class="sec-note">{{ range ? range[0] + ' ~ ' + range[1] + '（按发生日期筛选）' : '全部' }}</span></div>
      <el-table :data="list" border stripe>
        <el-table-column prop="droneCode" label="无人机" width="110" fixed />
        <el-table-column label="费用类型" width="105" align="center">
          <template #default="{ row }"><el-tag size="small">{{ row.type }}</el-tag></template>
        </el-table-column>
        <el-table-column label="金额" width="130" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.amount) }}</span></template>
        </el-table-column>
        <el-table-column prop="occurredAt" label="发生日期" width="120" />
        <el-table-column prop="sourceOrder" label="来源单据" width="130" />
      </el-table>
    </div>
  </div>
</template>