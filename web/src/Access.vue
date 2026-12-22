<!-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | AGPL-3.0, see NOTICE -->
<script setup>
import { ref, onMounted, onUnmounted } from 'vue'
import { nui } from './nui'
const enabled = ref(false)
const rows = ref([])
const identifier = ref('')
const send = (type, value) => nui('access', { type, value })
const on = e => {
  if (e.data.action !== 'access') return
  enabled.value = e.data.data.enabled
  rows.value = Array.isArray(e.data.data.rows) ? e.data.data.rows : []
}
const add = () => {
  if (!identifier.value.trim()) return
  send('add', identifier.value)
  identifier.value = ''
}
onMounted(() => { window.addEventListener('message', on); send('get') })
onUnmounted(() => window.removeEventListener('message', on))
</script>
<template>
  <button class="toggle wide" :class="{ on: enabled }" :aria-pressed="enabled" @click="send('mode', !enabled)">
    <span>Whitelist mode</span><b>{{ enabled ? 'On' : 'Off' }}</b>
  </button>
  <div class="bar">
    <input v-model="identifier" placeholder="license:..., discord:..., steam:... or hwid:..." @keydown.enter="add" />
    <button @click="add">Add</button>
  </div>
  <p v-if="!rows.length">No one is on the server access list yet. Admins and anti-cheat whitelist can still join.</p>
  <div v-for="row in rows" :key="row.id" class="row">
    <span>{{ row.player_name }}<small>{{ row.identifier }}</small></span>
    <button class="danger" @click="send('remove', row.id)">Remove</button>
  </div>
</template>
