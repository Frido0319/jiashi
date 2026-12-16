import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import { fileURLToPath } from 'node:url'
export default defineConfig({
  plugins:[vue()],
  resolve:{alias:{'@kesplus/design-components/lib/stories/materials/business/select/select-picker.vue.js':fileURLToPath(new URL('./LocalPicker.vue',import.meta.url))}}
})
