<script>
import { ElMessage } from 'element-plus'
import { archiveApi } from '../api'
import { tag, money, today, errMsg } from '../utils'

export default {
  name: 'InsureView',
  data() {
    return {
      policies: [], inspections: [], drones: [], dlgP: false, dlgI: false,
      pf: { policyNo: '', droneCode: '', insurer: '平安保险', type: '机身一切险', amount: 35000, premium: 3000, endDate: '' },
      inf: { droneCode: '', org: '省计量院', conclusion: '合格', nextDate: '', fee: 1200 },
    }
  },
  mounted() {
    this.load()
    archiveApi.get('/drones').then((r) => { this.drones = r.data }).catch(() => {})
  },
  methods: {
    money, tag,
    pc(s) { return this.policies.filter((p) => p.status === s).length },
    icnt(s) { return this.inspections.filter((i) => i.conclusion === s).length },
    load() {
      archiveApi.get('/policies').then((r) => { this.policies = r.data }).catch(() => {})
      archiveApi.get('/inspections').then((r) => { this.inspections = r.data }).catch(() => {})
    },
    // 保存时后端按到期日自动计算状态：有效 / 临期(≤30天) / 过期
    /** 保单动作：activate 生效 / renew 续保 / renewDone 续保完成 / expire 失效 */
    policyAct(row, action) {
      const label = { activate: '生效', renew: '续保', renewDone: '续保完成', expire: '失效' }[action]
      const call = {
        activate: () => archiveApi.post('/policies/' + row.policyNo + '/activate'),
        renew: () => archiveApi.post('/policies/' + row.policyNo + '/renew'),
        renewDone: () => {
          const def = row.premium && Number(row.premium) > 0 ? String(row.premium) : '3000'
          return this.$prompt('请输入本次续保保费（元）', '续保完成', {
            inputValue: def,
            inputPattern: /^[0-9]+(\.[0-9]{1,2})?$/,
            inputErrorMessage: '请填写数字金额',
          }).then(({ value }) => archiveApi.post('/policies/' + row.policyNo + '/renew/done', null, { params: { premium: value } }))
        },
        expire: () => archiveApi.post('/policies/' + row.policyNo + '/expire'),
      }[action]
      this.$confirm('确认对保单 ' + row.policyNo + ' 执行「' + label + '」？', '保单' + label, { type: 'warning' })
        .then(call)
        .then((r) => {
          const d = r.data || {}
          ElMessage.success(row.policyNo + ' 已' + label + (d.endDate ? '，到期日 ' + d.endDate : ''))
          this.load()
        })
        .catch((e) => { if (e !== 'cancel') ElMessage.error(errMsg(e)) })
    },
    /** 手动执行到期检查（与每日 02:00 定时任务同一套逻辑） */
    expiryCheck() {
      archiveApi.post('/policies/expiry-check')
        .then(() => {
          ElMessage.success('到期检查已执行：保单状态与年检剩余天数已刷新')
          this.load()
        })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    addPolicy() {
      if (!this.pf.policyNo || !this.pf.endDate) return ElMessage.warning('请填写保单号与到期日期')
      archiveApi.post('/policies', { ...this.pf, startDate: today() }).then((r) => {
        ElMessage.success('保单已创建，状态（按到期日计算）：' + r.data.status)
        this.dlgP = false
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    // 后端计算剩余天数
    addInspection() {
      if (!this.inf.droneCode || !this.inf.nextDate) return ElMessage.warning('请选择无人机并填写下次年检日期')
      archiveApi.post('/inspections', { ...this.inf, inspectedAt: today() }).then((r) => {
        ElMessage.success('年检已登记，剩余 ' + r.data.remainDays + ' 天' +
          (r.data.conclusion === '合格' ? '（合格已恢复飞行资格）' : ''))
        this.dlgI = false
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>保险与年检</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="保单总数" :value="policies.length" unit="张" :sub="'有效 ' + pc('有效') + ' · 临期 ' + pc('临期')" tone="blue" />
      <stat-card title="30天内到期" :value="pc('临期')" unit="张" sub="临期状态提醒" tone="orange" />
      <stat-card title="已过期" :value="pc('过期')" unit="张" sub="需要续保" tone="red" />
      <stat-card title="年检记录" :value="inspections.length" unit="条" :sub="'合格 ' + icnt('合格') + ' 条'" tone="green" />
    </div>

    <div class="split">
      <div class="half card">
        <div class="sec-title">保单台账<span class="sec-note">按到期日自动计算 有效/临期/过期</span></div>
        <div class="toolbar">
          <el-button type="primary" @click="dlgP = true">新增保单</el-button>
      <el-button v-if="$can('archiveWrite')" plain @click="expiryCheck">执行到期检查</el-button>
        </div>
        <el-table :data="policies" border stripe>
          <el-table-column prop="policyNo" label="保单号" width="120" />
          <el-table-column prop="droneCode" label="无人机" width="100" />
          <el-table-column prop="insurer" label="保险公司" width="105" />
          <el-table-column prop="type" label="险种" width="110" />
          <el-table-column label="保额" width="95" align="right">
            <template #default="{ row }"><span class="money">{{ money(row.amount) }}</span></template>
          </el-table-column>
          <el-table-column prop="endDate" label="到期日期" width="115" />
          <el-table-column label="状态" width="85" align="center">
            <template #default="{ row }"><el-tag :type="tag(row.status)" size="small">{{ row.status }}</el-tag></template>
          </el-table-column>
      <el-table-column label="操作" width="210" fixed="right">
        <template #default="{ row }">
          <el-button v-if="$can('archiveWrite') && row.status === '待生效'" link type="primary" size="small"
                     @click="policyAct(row, 'activate')">生效</el-button>
          <el-button v-if="$can('archiveWrite') && ['有效','临期','过期'].includes(row.status)" link type="warning" size="small"
                     @click="policyAct(row, 'renew')">续保</el-button>
          <el-button v-if="$can('archiveWrite') && row.status === '续保中'" link type="success" size="small"
                     @click="policyAct(row, 'renewDone')">续保完成</el-button>
          <el-button v-if="$can('archiveWrite') && row.status !== '已失效'" link type="info" size="small"
                     @click="policyAct(row, 'expire')">失效</el-button>
          <span v-if="row.status === '已失效'" class="muted">—</span>
        </template>
      </el-table-column>
        </el-table>
      </div>
      <div class="half card">
        <div class="sec-title">年检台账<span class="sec-note">合格恢复飞行资格（停用→在用）</span></div>
        <div class="toolbar">
          <el-button type="primary" @click="dlgI = true">登记年检</el-button>
        </div>
        <el-table :data="inspections" border stripe>
          <el-table-column prop="droneCode" label="无人机" width="100" />
          <el-table-column prop="inspectedAt" label="上次年检" width="110" />
          <el-table-column prop="org" label="机构" width="110" />
          <el-table-column label="结论" width="85" align="center">
            <template #default="{ row }"><el-tag :type="tag(row.conclusion)" size="small">{{ row.conclusion }}</el-tag></template>
          </el-table-column>
          <el-table-column prop="nextDate" label="下次年检" width="110" />
          <el-table-column label="剩余天数" width="95" align="center">
            <template #default="{ row }">
              <span :style="row.remainDays < 30 ? 'color:#E6A23C;font-weight:700' : ''">{{ row.remainDays }}</span>
            </template>
          </el-table-column>
        </el-table>
      </div>
    </div>

    <el-dialog v-model="dlgP" title="新增保单" width="460px">
      <el-form label-width="90px">
        <el-form-item label="保单号" required><el-input v-model="pf.policyNo" placeholder="如 POL2026002" /></el-form-item>
        <el-form-item label="无人机">
          <el-select v-model="pf.droneCode" style="width: 100%">
            <el-option v-for="d in drones" :key="d.code" :label="d.code" :value="d.code" />
          </el-select>
        </el-form-item>
        <el-form-item label="保险公司"><el-input v-model="pf.insurer" /></el-form-item>
        <el-form-item label="险种"><el-input v-model="pf.type" /></el-form-item>
        <el-form-item label="保额(元)">
          <el-input-number v-model="pf.amount" :min="0" :step="1000" style="width: 100%" />
        </el-form-item>
        <el-form-item label="保费(元)">
          <el-input-number v-model="pf.premium" :min="0" :step="500" style="width: 100%" />
        </el-form-item>
        <el-form-item label="到期日期"><el-date-picker v-model="pf.endDate" type="date" value-format="YYYY-MM-DD" placeholder="选择到期日期" style="width: 100%" /></el-form-item>
      </el-form>
      <div class="note-box">保存时按到期日自动计算状态：&gt;30 天有效，≤30 天临期，已过期。</div>
      <template #footer>
        <el-button @click="dlgP = false">取消</el-button>
        <el-button type="primary" @click="addPolicy">创建</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="dlgI" title="登记年检" width="460px">
      <el-form label-width="90px">
        <el-form-item label="无人机">
          <el-select v-model="inf.droneCode" style="width: 100%">
            <el-option v-for="d in drones" :key="d.code" :label="d.code" :value="d.code" />
          </el-select>
        </el-form-item>
        <el-form-item label="年检机构"><el-input v-model="inf.org" /></el-form-item>
        <el-form-item label="年检结论">
          <el-radio-group v-model="inf.conclusion">
            <el-radio value="合格">合格</el-radio>
            <el-radio value="不合格">不合格</el-radio>
          </el-radio-group>
        </el-form-item>
        <el-form-item label="年检费用(元)">
          <el-input-number v-model="inf.fee" :min="0" :step="100" style="width: 100%" />
        </el-form-item>
        <el-form-item label="下次年检"><el-date-picker v-model="inf.nextDate" type="date" value-format="YYYY-MM-DD" placeholder="选择下次年检日期" style="width: 100%" /></el-form-item>
      </el-form>
      <div class="note-box">自动计算剩余天数；合格结论将恢复停用无人机的飞行资格（合格恢复飞行资格）。</div>
      <template #footer>
        <el-button @click="dlgI = false">取消</el-button>
        <el-button type="primary" @click="addInspection">登记</el-button>
      </template>
    </el-dialog>
  </div>
</template>