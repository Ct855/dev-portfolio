<script>
import { ElMessage, ElMessageBox } from 'element-plus'
import { inventoryApi, maintenanceApi } from '../api'
import { tag, money, num, errMsg } from '../utils'

export default {
  name: 'SpareView',
  data() {
    return { parts: [], reserves: [], movements: [], orderNo: '', orders: [] }
  },
  computed: {
    sumStock() { return this.parts.reduce((s, p) => s + num(p.stock), 0) },
    sumReserved() { return this.parts.reduce((s, p) => s + num(p.reserved), 0) },
    lowCnt() { return this.parts.filter((p) => p.stock < num(p.safetyStock)).length },
  },
  mounted() { this.load() },
  methods: {
    money, tag,
    rc(s) { return this.reserves.filter((r) => r.status === s).length },
    load() {
      inventoryApi.get('/parts').then((r) => { this.parts = r.data }).catch((e) => ElMessage.error(errMsg(e)))
      inventoryApi.get('/reserves').then((r) => { this.reserves = r.data }).catch(() => {})
      // 真实的出入库流水（入库/预占/释放/出库/退库/核销）
      inventoryApi.get('/movements').then((r) => { this.movements = r.data }).catch(() => {})
      // 工单下拉：只列未作废工单（预占 / 出库 / 释放都基于工单）
      maintenanceApi.get('/orders').then((r) => {
        this.orders = (r.data || []).filter((o) => o.status !== '已作废')
      }).catch(() => {})
    },
    mvTag(t) {
      return { 入库: 'success', 出库: 'primary', 预占: 'warning', 释放: 'info', 退库: 'warning', 核销: 'info' }[t] || 'info'
    },
    // 预占：lines 为空 → 后端自动远程查询工单配件需求（跨服务）
    doReserve() {
      if (!this.orderNo) return ElMessage.warning('请选择工单')
      inventoryApi.post('/parts/reserve', { orderNo: this.orderNo, lines: [] }).then((r) => {
        if (r.data.ok) ElMessage.success('预占成功：预占单 ' + r.data.reserveNo + '（可用量↓ 预占量↑）')
        else ElMessage({ message: '缺件（未预占）：' + (r.data.shortages || []).join('；'), type: 'warning', duration: 6000 })
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    // 出库：预占转出库，返回出库金额与安全库存建议
    doDispatch() {
      if (!this.orderNo) return ElMessage.warning('请选择工单')
      ElMessageBox.confirm(
        '直接出库会扣减库存，并让该工单的「配件出库」一并完成（工单侧再点出库会自动同步，不会重复扣减）。',
        '确认出库 ' + this.orderNo,
        { type: 'warning', confirmButtonText: '确认出库', cancelButtonText: '取消' },
      ).then(() => {
        inventoryApi.post('/parts/dispatch', null, { params: { orderNo: this.orderNo } }).then((r) => {
          const extra = r.data.alreadyOut ? '（该预占单此前已出库，本次未重复扣减）' : '，金额 ' + r.data.amount + ' 元'
          ElMessage.success('出库完成' + extra + (r.data.advice ? '；' + r.data.advice : ''))
          this.load()
        }).catch((e) => ElMessage.error(errMsg(e)))
      }).catch(() => {})
    },
    // 释放预占：工单作废时调用，可用量恢复
    doRelease() {
      if (!this.orderNo) return ElMessage.warning('请选择工单')
      inventoryApi.post('/parts/release', null, { params: { orderNo: this.orderNo } }).then(() => {
        ElMessage.success('预占已释放（可用量已恢复）')
        this.load()
      }).catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 补货入库：补货中 → 在库可用（数量按缺口补到安全库存） */
    restock(row) {
      const qty = Math.max(1, num(row.safetyStock) - num(row.stock))
      inventoryApi.post('/parts/' + row.partNo + '/restock', null, { params: { qty } })
        .then(() => { ElMessage.success(row.partNo + ' 补货入库 ' + qty + ' 件'); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },
    /** 核销：已出库 → 已核销 */
    writeOff(row) {
      inventoryApi.post('/parts/' + row.partNo + '/write-off')
        .then(() => { ElMessage.success(row.partNo + ' 已核销'); this.load() })
        .catch((e) => ElMessage.error(errMsg(e)))
    },

  },
}
</script>

<template>
  <div>
    <div class="page-head">
      <h2>备件库存</h2>
    </div>

    <div class="stat-grid">
      <stat-card title="备件种类" :value="parts.length" unit="种" sub="周转 / 消耗 / 时控件" tone="blue" />
      <stat-card title="库存总量" :value="sumStock" unit="件" :sub="'预占中 ' + sumReserved + ' 件'" tone="green" />
      <stat-card title="预占单" :value="reserves.length" unit="单" :sub="'已出库 ' + rc('已出库') + ' 单'" tone="purple" />
      <stat-card title="低于安全库存" :value="lowCnt" unit="种" sub="已生成补货建议" tone="red" />
    </div>

    <div class="card">
      <div class="sec-title">库存联动操作<span class="sec-note">选择工单执行（预占将远程查询工单配件需求）</span></div>
      <div class="inline-form">
        <span class="lb">工单号</span>
        <el-select v-model="orderNo" filterable clearable placeholder="选择工单" style="width: 280px"
                   no-data-text="暂无未作废工单">
          <el-option v-for="o in orders" :key="o.orderNo" :value="o.orderNo"
                     :label="o.orderNo + ' · ' + o.droneCode + ' · ' + o.status" />
        </el-select>
        <el-button v-if="$can('inventoryOps')" type="primary" @click="doReserve">预占</el-button>
        <el-button v-if="$can('inventoryOps')" type="success" plain @click="doDispatch">出库</el-button>
        <el-button v-if="$can('inventoryOps')" type="warning" plain @click="doRelease">释放预占</el-button>
      </div>
    </div>

    <div class="card">
      <div class="sec-title">备件台账<span class="sec-note">可用量 = 库存 − 预占</span></div>
      <el-table :data="parts" border stripe>
        <el-table-column prop="partNo" label="件号" width="95" fixed />
        <el-table-column prop="name" label="名称" width="140" />
        <el-table-column label="分类" width="90" align="center">
          <template #default="{ row }"><el-tag size="small">{{ row.category }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="stock" label="库存" width="80" align="center" />
        <el-table-column prop="reserved" label="预占" width="80" align="center" />
        <el-table-column label="可用量" width="85" align="center">
          <template #default="{ row }"><b>{{ row.available }}</b></template>
        </el-table-column>
        <el-table-column prop="safetyStock" label="安全库存" width="90" align="center" />
        <el-table-column label="库存状态" width="130" align="center">
          <template #default="{ row }">
            <el-tag :type="row.available <= 0 ? 'danger' : row.stock < row.safetyStock ? 'warning' : 'success'" size="small">
              {{ row.available <= 0 ? '缺件' : row.stock < row.safetyStock ? '低于安全库存' : '正常' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="单价" width="100" align="right">
          <template #default="{ row }"><span class="money">{{ money(row.unitPrice) }}</span></template>
        </el-table-column>
        <el-table-column prop="restockAdvice" label="补货建议" width="190" show-overflow-tooltip>
          <template #default="{ row }">
            <span v-if="row.restockAdvice" style="color: #E6A23C">{{ row.restockAdvice }}</span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="170" fixed="right">
          <template #default="{ row }">
            <el-button v-if="$can('inventoryOps') && (row.status === '补货中' || row.stock < row.safetyStock)"
              link type="success" size="small" @click="restock(row)">补货入库</el-button>
            <el-button v-if="$can('inventoryAdmin') && row.status === '已出库'" link type="info" size="small" @click="writeOff(row)">核销</el-button>
            <span v-if="row.status !== '补货中' && row.status !== '已出库' && row.stock >= row.safetyStock"
              class="muted">—</span>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <div class="card">
      <div class="sec-title">预占单<span class="sec-note">预占 → 出库（两阶段）／作废释放</span></div>
      <el-table :data="reserves" border stripe>
        <el-table-column prop="reserveNo" label="预占单号" width="105" />
        <el-table-column prop="orderNo" label="关联工单" width="110" />
        <el-table-column prop="createdAt" label="日期" width="115" />
        <el-table-column label="状态" width="100" align="center">
          <template #default="{ row }"><el-tag :type="tag(row.status)" size="small">{{ row.status }}</el-tag></template>
        </el-table-column>
        <el-table-column label="配件" width="220">
          <template #default="{ row }">{{ (row.lines || []).map((l) => l.partNo + '×' + l.qty).join('，') }}</template>
        </el-table-column>
        <el-table-column label="出库金额" width="120" align="right">
          <template #default="{ row }">
            <span v-if="row.status === '已出库'" class="money">{{ money(row.amount) }}</span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="补货建议" show-overflow-tooltip>
          <template #default="{ row }">
            <span v-if="row.advice" style="color: #E6A23C">{{ row.advice }}</span>
            <span v-else class="muted">—</span>
          </template>
        </el-table-column>
      </el-table>
    </div>

    <div class="card">
      <div class="sec-title">最近出入库流水<span class="sec-note">入库 / 预占 / 释放 / 出库 / 退库 / 核销</span></div>
      <el-table :data="movements" border stripe max-height="300">
        <el-table-column prop="createdAt" label="日期" width="115" />
        <el-table-column label="类型" width="95" align="center">
          <template #default="{ row }"><el-tag :type="mvTag(row.type)" size="small">{{ row.type }}</el-tag></template>
        </el-table-column>
        <el-table-column prop="partNo" label="件号" width="110" />
        <el-table-column label="数量" width="85" align="center">
          <template #default="{ row }">{{ row.type === '核销' ? '—' : row.qty }}</template>
        </el-table-column>
        <el-table-column prop="refNo" label="关联单据" width="140" />
        <el-table-column prop="note" label="变动说明" show-overflow-tooltip />
      </el-table>
    </div>
  </div>
</template>