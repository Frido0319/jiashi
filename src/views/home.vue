<template><Food initial="explore" /></template>
<script setup>
import {defineRouteMeta} from '@kesplus/kesplus'
import Food from '../components/Food.vue'
defineRouteMeta({name:'home',title:'嘉食记',isHide:true})
</script>