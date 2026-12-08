<script>
import { ElMessage } from 'element-plus'
import { archiveApi } from '../api'
import { tag, money, errMsg } from '../utils'

export default {
  name: 'ArchiveView',
  data() {
    return {
      list: [], kw: '', st: '',
      dlgAdd: false, dlgSt: false, dlgParts: false, cur: null, target: '停飞', editCode: '',
      form: { code: '', model: '', purchasePrice: 100000 },
      parts: {
        frame: '', frameSn: '', frameMade: '', frameFw: '',
        power: '', powerSn: '', powerMade: '', powerFw: '',
        flightCtrl: '', flightCtrlSn: '', flightCtrlMade: '', flightCtrlFw: '',
        payload: '', payloadSn: '', payloadMade: '', payloadFw: '',
      },
      partsEdit: {
        frame: '', frameSn: '', frameMade: '', frameFw: '',
        power: '', powerSn: '', powerMade: '', powerFw: '',
        flightCtrl: '', flightCtrlSn: '', flightCtrlMade: '', flightCtrlFw: '',
        payload: '', payloadSn: '', payloadMade: '', payloadFw: '',
      },
      partRows: [
        { key: 'frame', label: '机架' },
        { key: 'power', label: '动力' },
        { key: 'flightCtrl', label: '飞控' },
        { key: 'payload', label: '载荷' },
      ],
    }
  },
  mounted() { this.load() },
  methods: {
    money, tag,
    cnt(s) { return this.list.filter((d) => d.status === s).length },
    load() {
      archiveApi.get('/drones', { params: { keyword: this.kw, status: this.st } })
        .then((r) => { this.list = r.data })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    add() {
      if (!this.form.code || !this.form.code.trim()) return ElMessage.warning('请填写设备编号')
      archiveApi.post('/drones', this.form).then((r) => {
        const code = r.data.code
        const keys = ['frame', 'power', 'flightCtrl', 'payload']
        const filled = keys.some((k) => (this.parts[k] || '').trim())
        const complete = keys.every((k) => (this.parts[k] || '').trim())
        const done = () => {
          ElMessage.success('建档成功：' + code + (complete
            ? '（四类部件齐全，已自动转在用）'
            : '（状态=建档中，请补录部件后再启用）'))
          this.dlgAdd = false
          this.resetForm()
          this.load()
        }
        if (!filled) return done()
        archiveApi.post('/drones/' + code + '/parts', this.parts).then(() => done())
          .catch((e) => ElMessage.error('部件登记失败：' + errMsg(e)))
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    activate(row) {
      archiveApi.post('/drones/' + row.code + '/activate')
        .then((r) => { ElMessage.success(row.code + ' 已启用，状态=' + r.data.status); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 四类部件编号是否已填齐 */
    partsReady(row) {
      try {
        const j = JSON.parse(row.partsJson || '{}')
        return ['机架', '动力', '飞控', '载荷'].every((k) => j[k] && (j[k]['编号'] || '').trim())
      } catch { return false }
    },
    /** 打开部件补录弹窗，回填已有值 */
    openParts(row) {
      this.editCode = row.code
      const blank = {
        frame: '', frameSn: '', frameMade: '', frameFw: '',
        power: '', powerSn: '', powerMade: '', powerFw: '',
        flightCtrl: '', flightCtrlSn: '', flightCtrlMade: '', flightCtrlFw: '',
        payload: '', payloadSn: '', payloadMade: '', payloadFw: '',
      }
      this.partsEdit = { ...blank }
      try {
        const j = JSON.parse(row.partsJson || '{}')
        const map = { 机架: 'frame', 动力: 'power', 飞控: 'flightCtrl', 载荷: 'payload' }
        Object.keys(map).forEach((label) => {
          const v = j[label]
          if (!v) return
          const k = map[label]
          this.partsEdit[k] = v['编号'] || ''
          this.partsEdit[k + 'Sn'] = v['序列号'] || ''
          this.partsEdit[k + 'Made'] = v['出厂日期'] || ''
          this.partsEdit[k + 'Fw'] = v['固件版本'] || ''
        })
      } catch { /* 旧数据格式异常时留空重填 */ }
      this.dlgParts = true
    },
    saveParts() {
      const missing = this.partRows.filter((p) => !(this.partsEdit[p.key] || '').trim()).map((p) => p.label)
      if (missing.length) return ElMessage.warning('还缺：' + missing.join(' / '))
      archiveApi.post('/drones/' + this.editCode + '/parts', this.partsEdit)
        .then((r) => {
          ElMessage.success(this.editCode + ' 部件已登记，状态=' + r.data.status)
          this.dlgParts = false
          this.load()
        })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 部件待补录（建档中）清单 */
    pendingParts() {
      archiveApi.get('/drones/pending-parts').then((r) => {
        this.list = r.data
        ElMessage.success(r.data.length ? ('待补录 ' + r.data.length + ' 台') : '没有待补录设备')
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    resetForm() {
      this.form = { code: '', model: '', purchasePrice: 100000 }
      this.parts = {
        frame: '', frameSn: '', frameMade: '', frameFw: '',
        power: '', powerSn: '', powerMade: '', powerFw: '',
        flightCtrl: '', flightCtrlSn: '', flightCtrlMade: '', flightCtrlFw: '',
        payload: '', payloadSn: '', payloadMade: '', payloadFw: '',
      }
    },
    openStatus(row) {
      this.cur = row
      this.target = row.status === '在用' ? '停飞' : '在用'
      this.dlgSt = true
    },
    changeStatus() {
      archiveApi.post('/drones/' + this.cur.code + '/status', null, { params: { status: this.target } })
        .then(() => {
          ElMessage.success(this.cur.code + ' 已变更为 ' + this.target)
          this.dlgSt = false
          this.load()
        }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>无人机档案</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="设备总数" :value="list.length" unit="架" :sub="'在用 ' + cnt('在用') + ' · 停飞 ' + cnt('停飞')" tone="blue" />
      <stat-card title="在用" :value="cnt('在用')" unit="架" sub="可执行飞行任务" tone="green" />
      <stat-card title="维修中" :value="cnt('维修中')" unit="架" sub="关联未闭环工单" tone="orange" />
      <stat-card title="报废 / 停飞" :value="cnt('报废') + cnt('停飞')" unit="架" sub="报废状态不可逆" tone="red" />
    </div>

    <div class="card">
      <div class="sec-title">档案台账<span class="sec-note">查询（档案服务 DAO selectArchivePage）</span></div>
      <div class="toolbar">
        <el-input v-model="kw" placeholder="设备编号搜索" clearable style="width: 200px" @keyup.enter="load" />
        <el-select v-model="st" placeholder="全部状态" clearable style="width: 140px">
          <el-option v-for="s in ['在用', '停飞', '维修中', '报废']" :key="s" :label="s" :value="s" />
        </el-select>
        <el-button type="primary" @click="load">查询</el-button>
        <span class="spacer"></span>
        <el-button v-if="$can('archiveWrite')" type="primary" plain @click="dlgAdd = true">新增档案</el-button>
      </div>
      <el-table :data="list" border stripe>
        <el-table-column prop="code" label="设备编号" width="130" fixed />
        <el-table-column prop="model" label="机型" width="170" />
        <el-table-column prop="totalHours" label="累计时长(h)" width="115" align="right" />
        <el-table-column prop="totalSorties" label="累计架次" width="100" align="right" />
        <el-table-column label="购置价" width="120" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.purchasePrice) }}</span></template>
        </el-table-column>
        <el-table-column prop="repairCount" label="维修次数" width="95" align="center" />
        <el-table-column label="上次维修" width="120">
          <template #default="{ row }">{{ row.lastRepairDate || '—' }}</template>
        </el-table-column>
        <el-table-column label="状态" width="95" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.status)" size="small">{{ row.status }}</el-tag></template>
        </el-table-column>
        <el-table-column label="操作" width="130" fixed="right">
          <template #default="{ row }">
            <el-button v-if="row.status === '建档中' && partsReady(row)" link type="success" size="small" @click="activate(row)">提交启用</el-button>
            <el-button v-else-if="row.status === '建档中'" link type="warning" size="small" @click="openParts(row)">补录部件</el-button>
            <el-button v-if="$can('archiveWrite')" link type="primary" size="small" @click="openStatus(row)">变更状态</el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="dlgAdd" title="新增设备档案" width="820px">
      <el-form label-width="90px">
        <el-form-item label="设备编号" required><el-input v-model="form.code" placeholder="如 UAV-004" /></el-form-item>
        <el-form-item label="机型"><el-input v-model="form.model" placeholder="如 M300 RTK" /></el-form-item>
        <el-form-item label="购置价(元)"><el-input-number v-model="form.purchasePrice" :min="0" :step="1000" style="width: 100%" /></el-form-item>
      </el-form>
      <div class="sec-title" style="margin: 4px 0 6px">四类部件档案（编号 / 序列号 / 出厂日期 / 固件版本，可稍后补录）</div>
      <el-table :data="partRows" border size="small">
        <el-table-column prop="label" label="类别" width="62" align="center" />
        <el-table-column label="编号">
          <template #default="{ row }"><el-input v-model="parts[row.key]" placeholder="必填" /></template>
        </el-table-column>
        <el-table-column label="序列号">
          <template #default="{ row }"><el-input v-model="parts[row.key + 'Sn']" /></template>
        </el-table-column>
        <el-table-column label="出厂日期">
          <template #default="{ row }"><el-input v-model="parts[row.key + 'Made']" placeholder="2024-05-01" /></template>
        </el-table-column>
        <el-table-column label="固件版本">
          <template #default="{ row }"><el-input v-model="parts[row.key + 'Fw']" /></template>
        </el-table-column>
      </el-table>
      <div class="note-box">新建无人机默认状态「建档中」；四类部件编号齐全后自动转「在用」，不齐则保留待补录。</div>
      <template #footer>
        <el-button @click="dlgAdd = false">取消</el-button>
        <el-button type="primary" @click="add">建档</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgParts" title="补录四类部件档案" width="820px">
      <div class="sec-title" style="margin: 0 0 6px">{{ editCode }}（编号必填，四项齐全后自动转「在用」）</div>
      <el-table :data="partRows" border size="small">
        <el-table-column prop="label" label="类别" width="62" align="center" />
        <el-table-column label="编号">
          <template #default="{ row }"><el-input v-model="partsEdit[row.key]" placeholder="必填" /></template>
        </el-table-column>
        <el-table-column label="序列号">
          <template #default="{ row }"><el-input v-model="partsEdit[row.key + 'Sn']" /></template>
        </el-table-column>
        <el-table-column label="出厂日期">
          <template #default="{ row }"><el-input v-model="partsEdit[row.key + 'Made']" placeholder="2024-05-01" /></template>
        </el-table-column>
        <el-table-column label="固件版本">
          <template #default="{ row }"><el-input v-model="partsEdit[row.key + 'Fw']" /></template>
        </el-table-column>
      </el-table>
      <template #footer>
        <el-button @click="dlgParts = false">取消</el-button>
        <el-button type="primary" @click="saveParts">保存</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgSt" title="变更设备状态" width="440px">
      <el-form label-width="90px">
        <el-form-item label="设备"><b>{{ cur ? cur.code : '' }}</b>（当前 {{ cur ? cur.status : '' }}）</el-form-item>
        <el-form-item label="目标状态">
          <el-radio-group v-model="target">
            <el-radio v-for="s in ['在用', '停飞', '维修中', '报废']" :key="s" :value="s">{{ s }}</el-radio>
          </el-radio-group>
        </el-form-item>
      </el-form>
      <div class="note-box">报废不可逆；存在未闭环工单将被拒绝（跨服务校验维保计划服务 checkNoOpenWorkOrder）。</div>
      <template #footer>
        <el-button @click="dlgSt = false">取消</el-button>
        <el-button type="primary" @click="changeStatus">确认变更</el-button>
      </template>
    </el-dialog>
  </div>
</template>