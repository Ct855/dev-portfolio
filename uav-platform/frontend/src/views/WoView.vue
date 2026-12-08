<script>
import { ElMessage } from 'element-plus'
import { archiveApi, maintenanceApi, inventoryApi } from '../api'
import { tag, money, errMsg } from '../utils'
import { roleText } from '../auth'

export default {
  name: 'WoView',
  data() {
    return {
      list: [], drones: [], parts: [], cur: null,
      dlgCreate: false, dlgHours: false, dlgCancel: false, dlgInspect: false,
      hoursMode: 'close', actualHours: 4, cancelReason: '计划变更',
      inspectPassed: true, inspectRemark: '',
      form: { droneCode: '', type: '维修', items: '', priority: '中', plannedHours: 2, laborRate: 80, lines: [{ partNo: '', qty: 1, oldPartDisposal: '留存' }] },
    }
  },
  mounted() { this.load() },
  methods: {
    /** 通知指定角色接手（跨身份交接，不用切换账号） */
    notifyRole(role, title, content, droneCode) {
      maintenanceApi.post('/notices/notify', null, { params: { role, title, content, droneCode } })
        .then(() => ElMessage.success('已通知' + roleText(role)))
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    money, tag,
    cnt(s) { return this.list.filter((o) => o.status === s).length },
    load() {
      maintenanceApi.get('/orders').then((r) => { this.list = r.data }).catch((e) => ElMessage.error(errMsg(e)))
      archiveApi.get('/drones').then((r) => { this.drones = r.data }).catch(() => {})
      inventoryApi.get('/parts').then((r) => { this.parts = r.data }).catch(() => {})
    },
    /** 自动补偿重试：批量重试缺件/失败的预占 */
    autoRetry() {
      maintenanceApi.post('/orders/auto-retry').then((r) => {
        ElMessage.success('补偿重试：尝试 ' + r.data.tried + ' 单，成功 ' + r.data.success + ' 单')
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    openCreate() { this.dlgCreate = true },
    /** 选配件时带出名称与单价，避免高价值判定拿不到金额 */
    onPartChange(index, partNo) {
      const line = this.form.lines[index]
      if (!line) return
      const p = this.parts.find((x) => x.partNo === partNo)
      if (p) { line.name = p.name; line.unitPrice = p.unitPrice } else { line.name = ''; line.unitPrice = 0 }
    },
    create() {
      if (!this.form.droneCode) return ElMessage.warning('请选择无人机')
      const body = { ...this.form, lines: this.form.lines.filter((l) => l.partNo) }
      maintenanceApi.post('/orders', body).then((r) => {
        ElMessage.success('工单 ' + r.data.orderNo + ' 已创建（待处理）；' + (r.data.note || '无配件需求'))
        this.dlgCreate = false
        this.cur = r.data
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    act(row, action, params, okText) {
      return maintenanceApi.post('/orders/' + row.orderNo + '/' + action, null, { params })
        .then((r) => {
          ElMessage.success(okText + '：' + r.data.status)
          this.cur = r.data
          this.load()
          return r.data
        }).catch((e) => { ElMessage.error(errMsg(e)); throw e })
    },
    submitApproval(row) { this.act(row, 'submit-approval', {}, '已提交审批') },
    approve(row) { this.act(row, 'approve', { approved: true, approver: '机务主管' }, '审批通过') },
    reject(row) { this.act(row, 'approve', { approved: false, approver: '机务主管', remark: '预算不足' }, '审批驳回') },
    start(row) { this.act(row, 'start', {}, '已开工') },
    openFinish(row) { this.cur = row; this.hoursMode = 'finish'; this.actualHours = row.plannedHours || 2; this.dlgHours = true },
    openClose(row) { this.cur = row; this.hoursMode = 'close'; this.actualHours = row.plannedHours || 2; this.dlgHours = true },
    doHours() {
      const row = this.cur
      if (this.hoursMode === 'finish') {
        this.act(row, 'finish', { actualHours: this.actualHours }, '维修完成，待检验').then(() => { this.dlgHours = false })
      } else {
        maintenanceApi.post('/orders/' + row.orderNo + '/close', null, { params: { actualHours: this.actualHours } })
          .then((r) => {
            const waiting = r.data.status === '检验中'
            ElMessage({
              message: waiting
                ? '已完工，工单转为「检验中」，请登记检验结论后再出库归档'
                : '工单已完成：' + (r.data.note || ''),
              type: waiting ? 'warning' : 'success',
              duration: 7000,
            })
            this.dlgHours = false; this.cur = r.data; this.load()
          }).catch((e) => ElMessage.error(errMsg(e)))
      }
    },
    openInspect(row, passed) { this.cur = row; this.inspectPassed = passed; this.inspectRemark = ''; this.dlgInspect = true },
    /** 工单是否涉及配件（有配件才需要出库） */
    hasParts(row) {
      if (!row) return false
      if (row.lines && row.lines.length) return true
      return !!(row.reserveNo && row.reserveNo.trim())
    },
    doInspect() {
      this.act(this.cur, 'inspect', { passed: this.inspectPassed, remark: this.inspectRemark },
        this.inspectPassed ? (this.hasParts(this.cur) ? '检验合格，待出库' : '检验合格，无配件直接归档') : '检验不合格，退回维修').then(() => { this.dlgInspect = false })
    },
    outbound(row) { this.act(row, 'outbound', {}, '配件已出库') },
    complete(row) { this.act(row, 'complete', {}, '费用已归集，工单归档') },
    openCancel(row) { this.cur = row; this.cancelReason = '计划变更'; this.dlgCancel = true },
    doCancel() {
      maintenanceApi.post('/orders/' + this.cur.orderNo + '/cancel', null, { params: { reason: this.cancelReason } })
        .then((r) => {
          ElMessage.success('工单已作废：' + (r.data.note || ''))
          this.dlgCancel = false; this.cur = r.data; this.load()
        }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>维修工单</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="工单总数" :value="list.length" unit="单" :sub="'待处理 ' + cnt('待处理') + ' 单'" tone="blue" />
      <stat-card title="待审批" :value="cnt('待审批')" unit="单" sub="需审批工单" tone="orange" />
      <stat-card title="维修中 / 检验中" :value="cnt('维修中') + cnt('检验中')" unit="单" sub="现场作业中" tone="purple" />
      <stat-card title="待出库" :value="cnt('待出库')" unit="单" sub="检验合格待出库" tone="warning" />
      <stat-card title="已完成" :value="cnt('已完成')" unit="单" sub="费用已归集" tone="green" />
      <stat-card title="已作废" :value="cnt('已作废')" unit="单" sub="预占已释放" tone="gray" />
    </div>

    <div class="card">
      <div class="sec-title">工单台账<span class="sec-note">变更需符合状态流转规则</span></div>
      <div class="toolbar">
        <el-button v-if="$can('orderCreate')" type="primary" @click="openCreate">新建工单</el-button>
        <el-button plain type="warning" @click="autoRetry">补偿重试（缺件单）</el-button>
        <span class="muted">填写配件明细将自动调用备件库存服务预占；关闭工单触发 出库→归集→累计</span>
      </div>
      <el-table :data="list" border stripe>
        <el-table-column prop="orderNo" label="工单号" width="100" fixed />
        <el-table-column label="类型" width="85" align="center">
          <template #default="{ row }"><el-tag size="small">{{ row.type }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="droneCode" label="无人机" width="100" />
        <el-table-column prop="items" label="维修项目" width="150" show-overflow-tooltip />
        <el-table-column label="计划/实际(h)" width="110" align="center">
          <template #default="{ row }">{{ row.plannedHours }} / {{ row.actualHours }}</template>
        </el-table-column>
        <el-table-column label="配件费" width="90" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.partsCost) }}</span></template>
        </el-table-column>
        <el-table-column prop="reserveNo" label="预占单" width="90" />
        <el-table-column label="审批" width="70" align="center">
          <template #default="{ row }"><span class="muted">{{ row.approver || '—' }}</span></template>
        </el-table-column>
        <el-table-column label="检验" width="70" align="center">
          <template #default="{ row }"><span class="muted">{{ row.inspectResult || '—' }}</span></template>
        </el-table-column>
        <el-table-column label="状态" width="85" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.status)" size="small">{{ row.status }}</el-tag></template>
        </el-table-column>
        <el-table-column label="操作" width="230" fixed="right">
          <template #default="{ row }">
            <template v-if="row.status === '待处理'">
              <el-button v-if="$can('orderCreate') && row.needApproval" link type="warning" size="small" @click="submitApproval(row)">送审</el-button>
              <el-button v-if="$can('orderHandle') && row.needApproval" link type="primary" size="small" @click="start(row)">开工（需审批）</el-button>
              <el-button v-if="$can('orderHandle') && !row.needApproval" link type="primary" size="small" @click="start(row)">开工</el-button>
              <el-button v-if="$can('orderHandle')" link type="success" size="small" @click="openClose(row)">一键完成</el-button>
              <el-button v-if="$can('orderManage')" link type="danger" size="small" @click="openCancel(row)">作废</el-button>
            </template>
            <template v-else-if="row.status === '待审批'">
              <el-button v-if="$can('orderApprove')" link type="success" size="small" @click="approve(row)">批准</el-button>
              <el-button v-if="$can('orderApprove')" link type="danger" size="small" @click="reject(row)">驳回</el-button>
              <el-button v-if="!$can('orderApprove')" link type="warning" size="small"
                         @click="notifyRole('FLEET', '维修工单待审批', '工单 ' + row.orderNo + '（' + row.droneCode + '）等待审批，请机队管理员处理', row.droneCode)">通知机队管理员审批</el-button>
            </template>
            <template v-else-if="row.status === '维修中'">
              <el-button v-if="$can('orderHandle')" link type="primary" size="small" @click="openFinish(row)">维修完成</el-button>
              <el-button v-if="$can('orderHandle')" link type="success" size="small" @click="openClose(row)">一键完成</el-button>
              <el-button v-if="$can('orderManage')" link type="danger" size="small" @click="openCancel(row)">作废</el-button>
            </template>
            <template v-else-if="row.status === '检验中'">
              <el-button v-if="$can('orderHandle')" link type="success" size="small" @click="openInspect(row, true)">检验合格</el-button>
              <el-button v-if="$can('orderHandle')" link type="danger" size="small" @click="openInspect(row, false)">不合格退回</el-button>
            </template>
            <template v-else-if="row.status === '待出库'">
              <el-button v-if="hasParts(row) && $can('inventoryOps')" link type="primary" size="small" @click="outbound(row)">配件出库</el-button>
              <el-button v-if="hasParts(row) && !$can('inventoryOps')" link type="warning" size="small"
                         @click="notifyRole('BATTERY', '工单待配件出库', '工单 ' + row.orderNo + '（' + row.droneCode + '）检验合格待出库，请备件管理员出库', row.droneCode)">通知备件管理员出库</el-button>
              <el-button v-if="!hasParts(row) && $can('orderHandle')" link type="success" size="small" @click="outbound(row)">无配件，直接归档</el-button>
              <el-button v-if="$can('orderManage')" link type="danger" size="small" @click="openCancel(row)">作废</el-button>
            </template>
            <template v-else-if="row.status === '已关闭'">
              <el-button v-if="$can('orderHandle')" link type="success" size="small" @click="complete(row)">归集归档</el-button>
            </template>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
      </el-table>
      <div class="note-box" v-if="cur && cur.note">最近操作：{{ cur.note }}</div>
    </div>

    <el-dialog v-model="dlgCreate" title="新建维修工单" width="640px">
      <el-form label-width="90px">
        <el-form-item label="无人机" required>
          <el-select v-model="form.droneCode" placeholder="选择设备" style="width: 100%">
            <el-option v-for="d in drones" :key="d.code" :label="d.code + '（' + d.model + '）'" :value="d.code" />
          </el-select>
        </el-form-item>
        <el-form-item label="工单类型">
          <el-radio-group v-model="form.type">
            <el-radio v-for="t in ['维修', '故障处理', '保养']" :key="t" :value="t">{{ t }}</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="维修项目"><el-input v-model="form.items" placeholder="如：更换2号电机与桨叶" /></el-form-item>
        <el-form-item label="优先级">
          <el-radio-group v-model="form.priority">
            <el-radio v-for="p in ['高', '中', '低']" :key="p" :value="p">{{ p }}</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="计划工时"><el-input-number v-model="form.plannedHours" :min="0.5" :step="0.5" /></el-form-item>
        <el-form-item label="工时单价"><el-input-number v-model="form.laborRate" :min="1" :step="10" /></el-form-item>
        <el-form-item label="配件明细">
          <div style="width: 100%">
            <div v-for="(l, i) in form.lines" :key="i" style="display: flex; gap: 8px; margin-bottom: 8px">
              <el-select v-model="l.partNo" placeholder="选择配件（可不选）" style="flex: 1" @change="(v) => onPartChange(i, v)">
                <el-option v-for="p in parts" :key="p.partNo" :label="p.name + '（' + p.partNo + '，可用' + p.available + '，¥' + p.unitPrice + '）'" :value="p.partNo" />
              </el-select>
              <el-input-number v-model="l.qty" :min="1" style="width: 110px" />
            <el-select v-model="l.oldPartDisposal" placeholder="旧件去向" style="width: 120px">
              <el-option v-for="d in ['报废', '返修', '留存']" :key="d" :label="d" :value="d" />
            </el-select>
              <el-button v-if="form.lines.length > 1" link type="danger" @click="form.lines.splice(i, 1)">✕</el-button>
            </div>
            <el-button size="small" plain type="primary" @click="form.lines.push({ partNo: '', qty: 1 })">＋ 添加配件</el-button>
          </div>
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dlgCreate = false">取消</el-button>
        <el-button type="primary" @click="create">提交工单</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgHours" :title="hoursMode === 'finish' ? '维修完成（登记实际工时）' : '一键完成工单（关闭）'" width="460px">
      <el-form label-width="100px">
        <el-form-item label="工单"><b>{{ cur ? cur.orderNo : '' }}</b></el-form-item>
        <el-form-item label="实际工时(h)" required><el-input-number v-model="actualHours" :min="0.1" :step="0.5" /></el-form-item>
      </el-form>
      <div class="note-box" v-if="hoursMode === 'finish'">维修中 → 检验中；随后可做质量检验（合格→待出库）。</div>
      <div class="note-box" v-else>一键完成＝开工→完工→检验合格→出库→费用归集→归档，跨服务三路联动。</div>
      <template #footer>
        <el-button @click="dlgHours = false">取消</el-button>
        <el-button type="success" @click="doHours">{{ hoursMode === 'finish' ? '确认完工' : '确认完成' }}</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgInspect" :title="inspectPassed ? '质量检验（合格）' : '质量检验（不合格退回）'" width="460px">
      <el-form label-width="90px">
        <el-form-item label="工单"><b>{{ cur ? cur.orderNo : '' }}</b></el-form-item>
        <el-form-item label="检验结论"><el-tag :type="inspectPassed ? 'success' : 'danger'">{{ inspectPassed ? (hasParts(cur) ? '合格 → 待出库' : '合格 → 无配件，直接归档') : '不合格 → 维修中' }}</el-tag></el-form-item>
        <el-form-item label="备注"><el-input v-model="inspectRemark" placeholder="如：试飞正常 / 电机异响未排除" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dlgInspect = false">取消</el-button>
        <el-button :type="inspectPassed ? 'success' : 'danger'" @click="doInspect">提交检验</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgCancel" title="作废工单" width="440px">
      <el-form label-width="90px">
        <el-form-item label="工单"><b>{{ cur ? cur.orderNo : '' }}</b></el-form-item>
        <el-form-item label="作废原因"><el-input v-model="cancelReason" placeholder="如：计划变更" /></el-form-item>
      </el-form>
      <div class="note-box">状态机校验：仅 待处理/待审批/维修中/检验中/待出库 可作废；作废不归集费用，已预占库存自动释放。</div>
      <template #footer>
        <el-button @click="dlgCancel = false">取消</el-button>
        <el-button type="danger" @click="doCancel">确认作废</el-button>
      </template>
    </el-dialog>
  </div>
</template>
