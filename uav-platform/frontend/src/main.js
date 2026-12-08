import { createApp } from 'vue'
import ElementPlus from 'element-plus'
import 'element-plus/dist/index.css'
import zhCn from 'element-plus/es/locale/lang/zh-cn'
import * as ElementPlusIconsVue from '@element-plus/icons-vue'

import App from './App.vue'
import router from './router'
import { can, currentRole } from './auth'
import StatCard from './components/StatCard.vue'
import BarChart from './components/BarChart.vue'
import HBarChart from './components/HBarChart.vue'
import './assets/style.css'

const app = createApp(App)

app.use(ElementPlus, { locale: zhCn })
app.use(router)

// 全局注册图标（模板中可直接 <Search /> <Bell /> 等）
Object.entries(ElementPlusIconsVue).forEach(([name, comp]) => app.component(name, comp))

// 全局注册共享展示组件
app.component('StatCard', StatCard)
app.component('BarChart', BarChart)
app.component('HBarChart', HBarChart)

// 模板里可直接用 $can('cap') / $role 判断按钮可见性
app.config.globalProperties.$can = can
app.config.globalProperties.$role = currentRole

app.mount('#app')