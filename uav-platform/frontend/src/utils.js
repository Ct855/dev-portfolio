/* 公共工具：金额/日期格式化 + 状态标签配色 */

export const money = (v) => (v == null ? '-' : Number(v).toLocaleString('zh-CN'))
export const today = () => new Date().toISOString().slice(0, 10)
export const dAgo = (n) => new Date(Date.now() - n * 864e5).toISOString().slice(0, 10)
export const num = (v, d = 0) => (v == null ? d : Number(v))
export const r1 = (v) => Math.round(v * 10) / 10
export const errMsg = (e) => (e && e.message) || String(e)

const TAGMAP = {
  '在用': 'success', '有效': 'success', '合格': 'success', '已关闭': 'info', '已累计': 'success',
  '待审核': 'warning', '待处理': 'warning', '临期': 'warning', '注意': 'warning',
  '已预占': 'primary', '驳回': 'danger', '逾期': 'danger', '报废': 'danger', '差': 'danger',
  '停飞': 'info', '建议停用': 'danger', '已作废': 'info', '已出库': 'success', '已释放': 'info',
  '过期': 'danger', '优': 'success', '良': 'primary', '关注': 'warning', '未评估': 'info',
  '高': 'danger', '中': 'warning', '低': 'info', '正常': 'success', '维修中': 'warning',
  '待审批': 'warning', '检验中': 'primary', '待出库': 'warning', '已完成': 'success',
  '在库': 'info', '在库可用': 'success', '报废审批中': 'warning', '已报废': 'danger',
  '待确认': 'warning', '已确认': 'primary', '已关联': 'primary', '已闭环': 'success', '已忽略': 'info',
  '待生效': 'info', '续保中': 'warning', '已失效': 'info',
  '待归集': 'warning', '已归集': 'success', '待调整': 'warning', '已调整': 'primary', '已锁定': 'info',
  '预占中': 'primary', '补货中': 'warning', '已核销': 'info',
  '待评估': 'info', '评估中': 'warning', '已评分': 'primary', '已生成建议': 'success', '已导出': 'info',
  '解析中': 'warning', '待补录': 'danger', '已延期': 'warning', '已转工单': 'primary',
  '建档中': 'info', '停飞': 'info', '计算中': 'warning',
}

export const tag = (s) => (s in TAGMAP ? TAGMAP[s] : 'info')