<script>
/* 纯 CSS 柱状图（与界面原型一致） */
export default {
  name: 'BarChart',
  props: {
    labels: { type: Array, default: () => [] },
    values: { type: Array, default: () => [] },
    color: { type: String, default: '#409EFF' },
    unit: { type: String, default: '' },
    height: { type: Number, default: 190 },
  },
  computed: {
    max() {
      return Math.max(1, ...this.values) * 1.18
    },
  },
}
</script>

<template>
  <div class="bar-chart" :style="{ height: height + 'px' }">
    <div class="bar-col" v-for="(v, i) in values" :key="i">
      <div class="bar-val">{{ v }}{{ unit }}</div>
      <div class="bar-wrap">
        <div class="bar" :style="{ height: (v / max * 100) + '%', background: color }"></div>
      </div>
      <div class="bar-label">{{ labels[i] }}</div>
    </div>
  </div>
</template>