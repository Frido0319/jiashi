<template>
  <select v-model="value" aria-label="门店分类">
    <option value="">{{placeholder}}</option>
    <option v-for="row in rows" :key="row.name" :value="row.name">{{row.name}}</option>
  </select>
</template>
<script setup>
import { ref,inject,onMounted } from 'vue'
const props=defineProps(['placeholder','requestOption'])
const value=defineModel()
const request=inject(Symbol.for('KRequest'))
const rows=ref([])
onMounted(async()=>{rows.value=await request.get(props.requestOption.url)})
</script>
<style scoped>select{width:100%;height:100%;min-height:40px;padding:0 10px;color:inherit;background:white;border:1px solid #e6e2d9;border-radius:10px}</style>
