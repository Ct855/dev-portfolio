<script>
import { ElMessage } from 'element-plus'
import { archiveApi, maintenanceApi } from '../api'
import { today, dAgo, errMsg } from '../utils'

export default {
  name: 'FaultView',
  data() {
    return {
      list: [], drones: [], stats: {}, range: [dAgo(90), today()], dlg: false,
      form: { droneCode: '', category: '动力', symptom: '', handling: '' },
      dlgLink: false, linkRow: null, linkOrderNo: '', orderOptions: [], orderLoading: false,
    }
  },
  mounted() {
    this.load()
    this.analyze()
    // 设备下拉来自档案服务（维保服务不提供 /drones）
    archiveApi.get('/drones').then((r) => { this.drones = r.data }).catch(() => {})
  },
  methods: {
    load() {
      maintenanceApi.get('/faults').then((r) => { this.list = r.data }).catch((e) => ElMessage.error(errMsg(e)))
    },
    // 可靠性分析：MTBF = 机队累计时长/故障次数
    analyze() {
      if (!this.range || this.range.length !== 2) return
      maintenanceApi.get('/faults/stats', { params: { from: this.range[0], to: this.range[1] } })
        .then((r) => {
          this.stats = r.data
          ElMessage.success('可靠性分析完成（区间 ' + this.range[0] + ' ~ ' + this.range[1] + '）')
        })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    // 登记时后端自动判定是否重复（同设备同分类 90 天内 ≥2 次）
    add() {
      if (!this.form.droneCode) return ElMessage.warning('请选择无人机')
      maintenanceApi.post('/faults', { ...this.form, occurredAt: today() }).then((r) => {
        ElMessage.success('故障已登记' + (r.data.repeated ? '（⚠ 重复故障：同设备同分类 90 天内 ≥2 次）' : ''))
        this.dlg = false
        this.load()
        this.analyze()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 故障状态流转：confirm 确认 / close 闭环 / ignore 忽略 */
    faultAct(row, action) {
      maintenanceApi.post('/faults/' + row.id + '/' + action).then(() => {
        ElMessage.success(row.droneCode + ' 故障：' + action + ' 成功')
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 打开「关联工单」弹窗：只列同设备、未作废的工单 */
    linkFault(row) {
      this.linkRow = row
      this.linkOrderNo = ''
      this.dlgLink = true
      this.orderLoading = true
      maintenanceApi.get('/orders').then((r) => {
        const all = r.data || []
        this.orderOptions = all.filter((o) => o.droneCode === row.droneCode && o.status !== '已作废')
      }).catch((e) => ElMessage.error(errMsg(e)))
        .finally(() => { this.orderLoading = false })
    },
    submitLink() {
      if (!this.linkOrderNo) return ElMessage.warning('请选择要关联的工单')
      maintenanceApi.post('/faults/' + this.linkRow.id + '/link', null, { params: { workOrderNo: this.linkOrderNo } })
        .then(() => {
          ElMessage.success('已关联工单 ' + this.linkOrderNo)
          this.dlgLink = false
          this.load()
        })
        .catch((e) => ElMessage.error(errMsg(e)))
    },

  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>故障与可靠性</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="故障总数" :value="stats.faultCount" unit="起" :sub="'重复 ' + (stats.repeatedFaultCount || 0) + ' 起'" tone="blue" />
      <stat-card title="重复性故障" :value="stats.repeatedFaultCount" unit="起" sub="需要专项检查" tone="red" />
      <stat-card title="MTBF" :value="stats.mtbf" unit="h" sub="机队累计时长/故障次数" tone="green" />
      <stat-card title="MTTR" :value="stats.mttr" unit="h" :sub="'重复故障率 ' + (stats.repeatRate || '—')" tone="orange" />
    </div>

    <div class="card">
      <div class="sec-title">可靠性分析<span class="sec-note">选择统计区间后点击分析</span></div>
      <div class="toolbar">
        <el-date-picker v-model="range" type="daterange" value-format="YYYY-MM-DD" start-placeholder="开始" end-placeholder="结束" />
        <el-button type="warning" plain @click="analyze">可靠性分析</el-button>
        <span class="spacer"></span>
        <el-button v-if="$can('faultHandle')" type="primary" @click="dlg = true">故障登记</el-button>
      </div>
    </div>

    <div class="card">
      <div class="sec-title">故障台账</div>
      <el-table :data="list" border stripe>
        <el-table-column prop="id" label="故障号" width="85" />
        <el-table-column prop="droneCode" label="无人机编号" width="125" />
        <el-table-column label="故障分类" width="105" align="center">
          <template #default="{ row }"><el-tag size="small">{{ row.category }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="symptom" label="故障现象" width="200" show-overflow-tooltip />
        <el-table-column prop="handling" label="处理方式" width="150" show-overflow-tooltip />
        <el-table-column prop="occurredAt" label="发生日期" width="115" />
        <el-table-column prop="repairHours" label="修复时长(h)" width="105" align="right" />
        <el-table-column label="是否重复" width="95" align="center">
          <template #default="{ row }">
            <el-tag v-if="row.repeated" type="danger" size="small">重复</el-tag>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="210" fixed="right">
          <template #default="{ row }">
            <el-button v-if="row.status === '待确认' && $can('faultHandle')" link type="warning" size="small" @click="faultAct(row, 'confirm')">确认</el-button>
            <el-button v-if="row.status === '已确认' && $can('faultHandle')" link type="primary" size="small" @click="linkFault(row)">关联工单</el-button>
            <el-button v-if="row.status === '已关联' && $can('faultHandle')" link type="success" size="small" @click="faultAct(row, 'close')">闭环</el-button>
            <el-button v-if="(row.status === '待确认' || row.status === '已确认') && $can('faultIgnore')" link type="info" size="small" @click="faultAct(row, 'ignore')">忽略</el-button>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <el-dialog v-model="dlgLink" title="关联工单" width="480px">
      <el-form label-width="90px">
        <el-form-item label="故障">
          <b>{{ linkRow ? linkRow.droneCode : '' }}</b>·{{ linkRow ? linkRow.category : '' }} · {{ linkRow ? linkRow.symptom : '' }}
        </el-form-item>
        <el-form-item label="维修工单" required>
          <el-select
            v-model="linkOrderNo"
            filterable
            clearable
            :loading="orderLoading"
            placeholder="请选择该设备的工单"
            style="width: 100%"
            no-data-text="该设备暂无未作废的工单">
            <el-option
              v-for="o in orderOptions"
              :key="o.orderNo"
              :value="o.orderNo"
              :label="o.orderNo + ' · ' + o.type + ' · ' + o.status" />
          </el-select>
        </el-form-item>
      </el-form>
      <div class="note-box" v-if="!orderLoading && !orderOptions.length">
        该设备还没有可关联的工单，请先到「维修工单」登记后再回来关联。
      </div>
      <template #footer>
        <el-button @click="dlgLink = false">取消</el-button>
        <el-button type="primary" :disabled="!linkOrderNo" @click="submitLink">确认关联</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlg" title="故障登记" width="500px">
      <el-form label-width="90px">
        <el-form-item label="无人机" required>
          <el-select v-model="form.droneCode" placeholder="选择设备" style="width: 100%">
            <el-option v-for="d in drones" :key="d.code" :label="d.code" :value="d.code" />
          </el-select>
        </el-form-item>
        <el-form-item label="故障分类">
          <el-select v-model="form.category" style="width: 100%">
            <el-option v-for="c in ['动力', '飞控', '载荷', '机架', '电气', '其他']" :key="c" :label="c" :value="c" />
          </el-select>
        </el-form-item>
        <el-form-item label="故障现象"><el-input v-model="form.symptom" /></el-form-item>
        <el-form-item label="处理方式"><el-input v-model="form.handling" /></el-form-item>
        <el-form-item label="修复时长(h)"><span class="muted">关联工单闭环后按实际工时自动写入</span></el-form-item>
      </el-form>
      <div class="note-box">登记时自动判定是否重复（同设备同分类 90 天内 ≥2 次）。关联工单后，该工单归档时故障会自动闭环；也可手工点「闭环」。</div>
      <template #footer>
        <el-button @click="dlg = false">取消</el-button>
        <el-button type="primary" @click="add">登记</el-button>
      </template>
    </el-dialog>
  </div>
</template>