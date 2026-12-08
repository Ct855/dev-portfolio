<script>
export default {
  name: 'StatCard',
  props: {
    title: { type: String, default: '' },
    value: { type: [String, Number], default: '' },
    unit: { type: String, default: '' },
    sub: { type: String, default: '' },
    tone: { type: String, default: 'blue' },
  },
}
</script>

<template>
  <div class="stat-card" :class="'tone-' + tone">
    <div class="stat-title">{{ title }}</div>
    <div class="stat-value">{{ value }}<span v-if="unit" class="unit">{{ unit }}</span></div>
    <div class="stat-sub" v-if="sub" v-html="sub"></div>
  </div>
</template>