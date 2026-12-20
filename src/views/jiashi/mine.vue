<template><Food initial="mine" /></template>
<script setup>
import {defineRouteMeta} from '@kesplus/kesplus'
import Food from '../../components/Food.vue'
defineRouteMeta({name:'jiashi_mine',title:'我的',isHide:true})
</script>