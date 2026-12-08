<script>
/* 纯 CSS 横向条形图（与界面原型一致） */
export default {
  name: 'HBarChart',
  props: {
    items: { type: Array, default: () => [] },
    width: { type: Number, default: 150 },
  },
}
</script>

<template>
  <div>
    <div class="hbar-row" v-for="(it, i) in items" :key="i">
      <div class="hbar-label">{{ it.label }}</div>
      <div class="hbar-track">
        <div class="hbar-fill" :style="{ width: it.pct + '%', background: it.color || '#409EFF' }"></div>
      </div>
      <div class="hbar-val" :style="{ width: width + 'px' }">{{ it.text }}</div>
    </div>
  </div>
</template>