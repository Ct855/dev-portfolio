<script>
import { ElMessage } from 'element-plus'
import { archiveApi, flightApi } from '../api'
import { tag, today, num, r1, errMsg } from '../utils'

export default {
  name: 'FlightView',
  data() {
    return {
      list: [], drones: [], dlg: false,
      form: { droneCode: '', flightDate: today(), missionType: '巡检', hours: 1.5, sorties: 1, operator: '' },
      dlgImport: false, importText: 'UAV-001,2026-10-30,巡检,2.5,3,张三',
      dlgFix: false,
      fixForm: { id: null, droneCode: '', flightDate: '', missionType: '巡检', hours: 1.5, sorties: 1, operator: '' },
    }
  },
  computed: {
    totalHours() {
      return r1(this.list.filter((r) => r.status === '已累计').reduce((s, r) => s + num(r.hours), 0))
    },
  },
  mounted() {
    this.load()
    archiveApi.get('/drones').then((r) => { this.drones = r.data }).catch(() => {})
  },
  methods: {
    tag,
    cnt(s) { return this.list.filter((r) => r.status === s).length },
    load() {
      flightApi.get('/records').then((r) => { this.list = r.data }).catch((e) => ElMessage.error(errMsg(e)))
    },
    submit() {
      if (!this.form.droneCode) return ElMessage.warning('请选择无人机')
      flightApi.post('/records', this.form).then(() => {
        ElMessage.success('已提交，待审核')
        this.dlg = false
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    // 审核通过 → 后端自动跨服务：回写档案累计 + 通知维保重算
    /** 导入飞控日志 */
    doImport() {
      flightApi.post('/records/import', this.importText, { headers: { 'Content-Type': 'text/plain' } })
        .then((r) => {
          ElMessage.success(r.data.message || '导入完成')
          this.dlgImport = false
          this.load()
        }).catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 待补录 / 已驳回 → 补录重提 */
    openFix(row) {
      this.fixForm = {
        id: row.id,
        droneCode: row.droneCode || '',
        flightDate: row.flightDate || today(),
        missionType: row.missionType || '巡检',
        hours: num(row.hours) > 0 ? num(row.hours) : 1.5,
        sorties: num(row.sorties) >= 1 ? num(row.sorties) : 1,
        operator: row.operator || '',
      }
      this.dlgFix = true
    },
    doFix() {
      if (!this.fixForm.droneCode) return ElMessage.warning('请填写或选择无人机编号')
      const { id, ...patch } = this.fixForm
      flightApi.post('/records/' + id + '/resubmit', patch).then((r) => {
        ElMessage.success('已补录重提：记录 #' + r.data.id + ' 状态=' + r.data.status)
        this.dlgFix = false
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 已累计 → 待审核（管理员授权回滚，档案累计同步扣减） */
    rollback(row) {
      this.$prompt('回滚将扣减该机累计时长/架次，请填写理由', '回滚已累计记录（管理员授权）', {
        inputPlaceholder: '如：重复录入 / 数据修正',
        inputValue: '数据修正',
      }).then(({ value }) => flightApi.post('/records/' + row.id + '/rollback', null, {
        params: { reason: value || '数据修正' },
      })).then(() => {
        ElMessage.success('已回滚为「待审核」，档案累计已扣减')
        this.load()
      }).catch(() => {})
    },
    audit(row, ok) {
      flightApi.post('/records/' + row.id + '/audit', null, { params: { approved: ok } })
        .then((r) => {
          (r.data.notes || []).forEach((n) => ElMessage({ message: n, type: 'success', duration: 5000 }))
          this.load()
          window.dispatchEvent(new CustomEvent('refresh-badge'))
        }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>飞行数据</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="记录总数" :value="list.length" unit="条" :sub="'待审核 ' + cnt('待审核') + ' 条'" tone="blue" />
      <stat-card title="待审核" :value="cnt('待审核')" unit="条" sub="审核后自动累计" tone="orange" />
      <stat-card title="已累计" :value="cnt('已累计')" unit="条" :sub="'累计 ' + totalHours + ' h'" tone="green" />
      <stat-card title="累计时长" :value="totalHours" unit="h" sub="本服务已累计记录求和" tone="purple" />
    </div>

    <div class="card">
      <div class="sec-title">飞行记录<span class="sec-note">提交校验：时长&gt;0、架次≥1</span></div>
      <div class="toolbar">
        <el-button v-if="$can('flightWrite')" type="primary" @click="dlg = true">新增飞行记录</el-button>
        <el-button v-if="$can('flightWrite')" plain @click="dlgImport = true">导入飞控日志</el-button>
        <span class="muted">审核通过将触发两路跨服务调用；导入按行解析，失败行进“待补录”</span>
      </div>
      <el-table :data="list" border stripe>
        <el-table-column prop="id" label="记录号" width="90" />
        <el-table-column prop="droneCode" label="无人机编号" width="125" />
        <el-table-column prop="flightDate" label="飞行日期" width="115" />
        <el-table-column prop="missionType" label="任务类型" width="100" align="center" />
        <el-table-column prop="hours" label="飞行时长(h)" width="115" align="right" />
        <el-table-column prop="sorties" label="架次" width="80" align="right" />
        <el-table-column prop="operator" label="操作员" width="100" />
        <el-table-column label="数据状态" width="105" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.status)" size="small">{{ row.status }}</el-tag></template>
        </el-table-column>
        <el-table-column label="操作" width="190" fixed="right">
          <template #default="{ row }">
            <template v-if="row.status === '待审核'">
              <el-button v-if="$can('flightAudit')" link type="success" size="small" @click="audit(row, true)">通过</el-button>
              <el-button v-if="$can('flightAudit')" link type="danger" size="small" @click="audit(row, false)">驳回</el-button>
            </template>
            <template v-else-if="row.status === '待补录' || row.status === '已驳回'">
              <el-button v-if="$can('flightWrite')" link type="warning" size="small" @click="openFix(row)">补录重提</el-button>
            </template>
            <template v-else-if="row.status === '已累计'">
              <el-button v-if="$can('flightAudit')" link type="info" size="small" @click="rollback(row)">回滚</el-button>
            </template>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="dlgImport" title="导入飞控日志（解析中→待审核/待补录）" width="560px">
      <el-input v-model="importText" type="textarea" :rows="8"
        placeholder="每行：设备编号,日期,任务类型,飞行时长,架次[,操作员]" />
      <div class="note-box">解析成功→待审核；缺字段/格式错误→待补录，可补录重提。</div>
      <template #footer>
        <el-button @click="dlgImport = false">取消</el-button>
        <el-button type="primary" @click="doImport">开始导入</el-button>
      </template>
    </el-dialog>
    <el-dialog v-model="dlg" title="新增飞行记录" width="500px">
      <el-form label-width="90px">
        <el-form-item label="无人机" required>
          <el-select v-model="form.droneCode" placeholder="选择设备" style="width: 100%">
            <el-option v-for="d in drones" :key="d.code" :label="d.code + '（' + d.model + '）'" :value="d.code" />
          </el-select>
        </el-form-item>
        <el-form-item label="飞行日期"><el-date-picker v-model="form.flightDate" type="date" value-format="YYYY-MM-DD" placeholder="选择飞行日期" style="width: 100%" /></el-form-item>
        <el-form-item label="任务类型"><el-input v-model="form.missionType" /></el-form-item>
        <el-form-item label="时长(h)" required><el-input-number v-model="form.hours" :min="0.1" :step="0.5" /></el-form-item>
        <el-form-item label="架次" required><el-input-number v-model="form.sorties" :min="1" /></el-form-item>
        <el-form-item label="操作员"><el-input v-model="form.operator" /></el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dlg = false">取消</el-button>
        <el-button type="primary" @click="submit">提交（待审核）</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgFix" title="补录并重提（待补录 / 已驳回 → 待审核）" width="520px">
      <el-form label-width="90px">
        <el-form-item label="记录号"><b>#{{ fixForm.id }}</b></el-form-item>
        <el-form-item label="无人机" required>
          <el-select v-model="fixForm.droneCode" filterable allow-create default-first-option
            placeholder="选择或直接输入设备编号" style="width: 100%">
            <el-option v-for="d in drones" :key="d.code" :label="d.code + '（' + d.model + '）'" :value="d.code" />
          </el-select>
        </el-form-item>
        <el-form-item label="飞行日期"><el-date-picker v-model="fixForm.flightDate" type="date" value-format="YYYY-MM-DD" placeholder="选择飞行日期" style="width: 100%" /></el-form-item>
        <el-form-item label="任务类型"><el-input v-model="fixForm.missionType" /></el-form-item>
        <el-form-item label="时长(h)" required><el-input-number v-model="fixForm.hours" :min="0.1" :step="0.5" /></el-form-item>
        <el-form-item label="架次" required><el-input-number v-model="fixForm.sorties" :min="1" /></el-form-item>
        <el-form-item label="操作员"><el-input v-model="fixForm.operator" /></el-form-item>
      </el-form>
      <div class="note-box">补录后记录回到「待审核」，需再审一次才累计。</div>
      <template #footer>
        <el-button @click="dlgFix = false">取消</el-button>
        <el-button type="primary" @click="doFix">保存并重提</el-button>
      </template>
    </el-dialog>
  </div>
</template>