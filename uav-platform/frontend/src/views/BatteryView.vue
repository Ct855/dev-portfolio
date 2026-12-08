<script>
import { ElMessage } from 'element-plus'
import { batteryApi } from '../api'
import { tag, r1, errMsg } from '../utils'

export default {
  name: 'BatteryView',
  data() {
    return {
      list: [], dlgCycle: false, dlgNew: false,
      cycleForm: { batteryNo: '', cycles: 10, measuredCapacity: 19000 },
      newForm: { batteryNo: '', model: 'TB60 电池包', ratedCapacity: 22000 },
    }
  },
  computed: {
    avgSoh() {
      const a = this.list.filter((b) => b.soh != null)
      return a.length ? r1(a.reduce((s, b) => s + b.soh, 0) / a.length) : '—'
    },
  },
  mounted() { this.load() },
  methods: {
    tag,
    cnt(s) { return this.list.filter((b) => b.healthLevel === s).length },
    cnt2(s) { return this.list.filter((b) => b.status === s).length },
    load() {
      batteryApi.get('/batteries').then((r) => { this.list = r.data }).catch((e) => ElMessage.error(errMsg(e)))
    },
    addCycle() {
      if (!this.cycleForm.batteryNo) return ElMessage.warning('请选择电池')
      batteryApi.post('/batteries/' + this.cycleForm.batteryNo + '/cycles', this.cycleForm).then((r) => {
        ElMessage.success('已登记，累计 ' + r.data.cycleCount + ' 循环')
        this.dlgCycle = false
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    // SOH = 实测容量 / 额定容量
    assess(row) {
      batteryApi.post('/batteries/' + row.batteryNo + '/assess').then((r) => {
        ElMessage.success(row.batteryNo + '：SOH=' + r.data.soh + '%（' + r.data.healthLevel + '）' +
          (r.data.status === '建议停用' ? '，已达停用阈值！' : ''))
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    assessAll() { this.list.forEach((b) => this.assess(b)) },
    /** 电池状态流转：install 装机 / remove 拆下 */
    act(row, action, okText) {
      batteryApi.post('/batteries/' + row.batteryNo + '/' + action)
        .then((r) => { ElMessage.success(row.batteryNo + ' ' + okText + '，当前：' + r.data.status); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 装机：选择无人机 → 在库转在用，并回写档案 */
    install(row) {
      this.$prompt('请输入装机无人机编号', '装配备用', { inputPlaceholder: 'UAV-001' })
        .then(({ value }) => batteryApi.post('/batteries/' + row.batteryNo + '/install', null, { params: { droneCode: value } }))
        .then((r) => { ElMessage.success(row.batteryNo + ' 已装机，档案已回写：' + (r.data.droneCode || '')); this.load() })
        .catch(() => {})
    },
    /** 提交报废申请：建议停用/在用/在库 → 报废审批中 */
    scrap(row) {
      batteryApi.post('/batteries/' + row.batteryNo + '/scrap',
        null, { params: { reason: row.soh != null && row.soh < 65 ? 'SOH 低于 65%' : '性能衰减' } })
        .then((r) => { ElMessage.success(row.batteryNo + ' 已提交报废，当前：' + r.data.status); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 报废审批：通过 → 已报废 */
    approveScrap(row, approved) {
      batteryApi.post('/batteries/' + row.batteryNo + '/scrap/approve',
        null, { params: { approved, approver: '机务主管' } })
        .then((r) => { ElMessage.success(row.batteryNo + (approved ? ' 已报废' : ' 驳回，回到建议停用')); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    addBattery() {
      if (!this.newForm.batteryNo) return ElMessage.warning('请填写电池编号')
      batteryApi.post('/batteries', this.newForm).then(() => {
        ElMessage.success('新电池已登记')
        this.dlgNew = false
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>电池管理</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="电池总数" :value="list.length" unit="块" :sub="'未评估 ' + cnt('未评估') + ' 块'" tone="blue" />
      <stat-card title="平均 SOH" :value="avgSoh" unit="%" sub="已评估电池加权平均" tone="green" />
      <stat-card title="报废预警" :value="cnt2('建议停用')" unit="块" sub="SOH &lt; 65% 报废阈值" tone="red" />
      <stat-card title="在用" :value="cnt2('在用')" unit="块" sub="可执行飞行任务" tone="purple" />
    </div>

    <div class="card">
      <div class="sec-title">电池台账<span class="sec-note">登记充放电自动累计循环数并更新实测容量</span></div>
      <div class="toolbar">
        <el-button v-if="$can('batteryAdmin')" type="primary" @click="dlgCycle = true">登记充放电记录</el-button>
        <el-button v-if="$can('batteryAdmin')" type="warning" plain @click="assessAll">健康度评估</el-button>
        <span class="spacer"></span>
        <el-button v-if="$can('batteryAdmin')" @click="dlgNew = true">新增电池</el-button>
      </div>
      <el-table :data="list" border stripe>
        <el-table-column prop="batteryNo" label="电池编号" width="110" fixed />
        <el-table-column prop="model" label="型号" width="120" />
        <el-table-column prop="ratedCapacity" label="额定容量" width="105" align="right" />
        <el-table-column prop="cycleCount" label="累计循环" width="95" align="center" />
        <el-table-column prop="measuredCapacity" label="实测容量" width="105" align="right" />
        <el-table-column label="SOH" width="170">
          <template #default="{ row }">
            <div v-if="row.soh != null" class="soh-cell">
              <el-progress :percentage="row.soh" :stroke-width="10"
                :status="row.soh < 65 ? 'exception' : row.soh >= 90 ? 'success' : 'warning'" />
            </div>
            <span v-else class="muted">未评估</span>
          </template>
        </el-table-column>
        <el-table-column label="健康等级" width="95" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.healthLevel)" size="small">{{ row.healthLevel }}</el-tag></template>
        </el-table-column>
        <el-table-column label="状态" width="105" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.status)" size="small">{{ row.status }}</el-tag></template>
        </el-table-column>
        <el-table-column label="操作" width="220" fixed="right">
          <template #default="{ row }">
            <el-button v-if="$can('batteryAdmin')" link type="primary" size="small" @click="assess(row)">评估</el-button>
            <template v-if="row.status === '在库'">
              <el-button v-if="$can('batteryOps')" link type="success" size="small" @click="install(row)">装机</el-button>
            </template>
            <template v-else-if="row.status === '在用'">
              <el-button v-if="$can('batteryOps')" link type="warning" size="small" @click="act(row, 'remove', '已拆下入库')">拆下</el-button>
            </template>
            <template v-if="row.status === '建议停用' || row.status === '在用' || row.status === '在库'">
              <el-button v-if="$can('batteryOps')" link type="danger" size="small" @click="scrap(row)">报废申请</el-button>
            </template>
            <template v-else-if="row.status === '报废审批中'">
              <el-button v-if="$can('batteryOps')" link type="danger" size="small" @click="approveScrap(row, true)">报废通过</el-button>
              <el-button v-if="$can('batteryOps')" link type="info" size="small" @click="approveScrap(row, false)">驳回</el-button>
            </template>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="dlgCycle" title="登记充放电记录" width="480px">
      <el-form label-width="110px">
        <el-form-item label="电池" required>
          <el-select v-model="cycleForm.batteryNo" style="width: 100%">
            <el-option v-for="b in list" :key="b.batteryNo" :label="b.batteryNo + '（' + b.model + '）'" :value="b.batteryNo" />
          </el-select>
        </el-form-item>
        <el-form-item label="本次循环数" required><el-input-number v-model="cycleForm.cycles" :min="1" /></el-form-item>
        <el-form-item label="实测容量" required>
          <el-input-number v-model="cycleForm.measuredCapacity" :min="1" :step="100" style="width: 100%" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dlgCycle = false">取消</el-button>
        <el-button type="primary" @click="addCycle">登记</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgNew" title="新增电池" width="440px">
      <el-form label-width="90px">
        <el-form-item label="电池编号" required><el-input v-model="newForm.batteryNo" placeholder="如 BAT-003" /></el-form-item>
        <el-form-item label="型号"><el-input v-model="newForm.model" /></el-form-item>
        <el-form-item label="额定容量" required>
          <el-input-number v-model="newForm.ratedCapacity" :min="1" :step="1000" style="width: 100%" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dlgNew = false">取消</el-button>
        <el-button type="primary" @click="addBattery">登记</el-button>
      </template>
    </el-dialog>
  </div>
</template>