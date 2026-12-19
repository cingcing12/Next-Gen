<script setup>
import { ref, computed, onMounted } from 'vue'
import {
  MessageSquare,
  Search,
  RefreshCw,
  Mail,
  Phone,
  Smartphone,
  Globe,
  Clock,
  CheckCircle2,
  Eye,
  Trash2,
  Inbox,
  Sparkles,
  Save,
  Loader2
} from 'lucide-vue-next'
import api from '../../api/axios'
import { useUIStore } from '../../stores/ui'

const ui = useUIStore()

const messages = ref([])
const counts = ref({ total: 0, new: 0, read: 0, replied: 0 })
const loading = ref(true)
const statusFilter = ref('all')
const searchQuery = ref('')
const selected = ref(null)
const adminNoteDraft = ref('')
const savingNote = ref(false)
const updatingStatus = ref(false)

const fetchMessages = async () => {
  loading.value = true
  try {
    const params = {}
    if (statusFilter.value !== 'all') params.status = statusFilter.value
    if (searchQuery.value.trim()) params.search = searchQuery.value.trim()

    const { data } = await api.get('/contact', { params })
    messages.value = data.messages || []
    counts.value = data.counts || { total: 0, new: 0, read: 0, replied: 0 }

    if (selected.value) {
      const updated = messages.value.find((m) => m._id === selected.value._id)
      if (updated) {
        selected.value = updated
        adminNoteDraft.value = updated.adminNote || ''
      } else {
        selected.value = messages.value[0] || null
        adminNoteDraft.value = selected.value?.adminNote || ''
      }
    } else if (messages.value.length > 0) {
      selected.value = messages.value[0]
      adminNoteDraft.value = selected.value.adminNote || ''
    }
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to load messages', 'error')
  } finally {
    loading.value = false
  }
}

onMounted(fetchMessages)

const selectMessage = async (msg) => {
  selected.value = msg
  adminNoteDraft.value = msg.adminNote || ''

  if (msg.status === 'new') {
    try {
      const { data } = await api.patch(`/contact/${msg._id}`, { status: 'read' })
      msg.status = data.status
      counts.value.new = Math.max(0, counts.value.new - 1)
      counts.value.read += 1
    } catch (_) {
      // silent
    }
  }
}

const setStatus = async (status) => {
  if (!selected.value || selected.value.status === status) return
  updatingStatus.value = true
  const prev = selected.value.status
  try {
    const { data } = await api.patch(`/contact/${selected.value._id}`, { status })
    selected.value.status = data.status
    const idx = messages.value.findIndex((m) => m._id === selected.value._id)
    if (idx !== -1) messages.value[idx].status = data.status

    if (counts.value[prev] !== undefined) counts.value[prev] = Math.max(0, counts.value[prev] - 1)
    if (counts.value[status] !== undefined) counts.value[status] += 1

    ui.toast(`Marked as ${status}`, 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to update status', 'error')
  } finally {
    updatingStatus.value = false
  }
}

const saveNote = async () => {
  if (!selected.value) return
  savingNote.value = true
  try {
    const { data } = await api.patch(`/contact/${selected.value._id}`, {
      adminNote: adminNoteDraft.value
    })
    selected.value.adminNote = data.adminNote
    const idx = messages.value.findIndex((m) => m._id === selected.value._id)
    if (idx !== -1) messages.value[idx].adminNote = data.adminNote
    ui.toast('Admin note saved', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to save note', 'error')
  } finally {
    savingNote.value = false
  }
}

const removeMessage = async (msg) => {
  const ok = await ui.confirm(
    'Delete Message',
    `Remove message from ${msg.name}? This cannot be undone.`
  )
  if (!ok) return

  try {
    await api.delete(`/contact/${msg._id}`)
    messages.value = messages.value.filter((m) => m._id !== msg._id)
    counts.value.total = Math.max(0, counts.value.total - 1)
    if (counts.value[msg.status] !== undefined) {
      counts.value[msg.status] = Math.max(0, counts.value[msg.status] - 1)
    }
    if (selected.value?._id === msg._id) {
      selected.value = messages.value[0] || null
      adminNoteDraft.value = selected.value?.adminNote || ''
    }
    ui.toast('Message deleted', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to delete message', 'error')
  }
}

const formatDate = (iso) => {
  if (!iso) return ''
  const d = new Date(iso)
  return d.toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  })
}

const statusBadgeClass = (status) => {
  if (status === 'new') return 'bg-indigo-50 text-indigo-700 border-indigo-200'
  if (status === 'replied') return 'bg-emerald-50 text-emerald-700 border-emerald-200'
  return 'bg-slate-100 text-slate-600 border-slate-200'
}

const filteredMessages = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  return messages.value.filter((m) => {
    const matchStatus = statusFilter.value === 'all' || m.status === statusFilter.value
    if (!matchStatus) return false
    if (!q) return true
    return (
      m.name?.toLowerCase().includes(q) ||
      m.email?.toLowerCase().includes(q) ||
      m.phone?.toLowerCase().includes(q) ||
      m.topic?.toLowerCase().includes(q) ||
      m.message?.toLowerCase().includes(q)
    )
  })
})
</script>

<template>
  <div class="space-y-6">
    <!-- Top Stats -->
    <div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
      <div class="bg-white rounded-2xl border border-slate-200/80 p-4 flex items-center justify-between shadow-sm">
        <div>
          <p class="text-xs font-semibold text-slate-500 uppercase tracking-wider">Total</p>
          <p class="text-2xl font-extrabold text-slate-900 mt-1">{{ counts.total }}</p>
        </div>
        <div class="w-10 h-10 rounded-xl bg-slate-100 text-slate-700 flex items-center justify-center">
          <Inbox class="w-5 h-5" />
        </div>
      </div>

      <div class="bg-white rounded-2xl border border-slate-200/80 p-4 flex items-center justify-between shadow-sm">
        <div>
          <p class="text-xs font-semibold text-indigo-600 uppercase tracking-wider">Unread</p>
          <p class="text-2xl font-extrabold text-slate-900 mt-1">{{ counts.new }}</p>
        </div>
        <div class="w-10 h-10 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
          <Sparkles class="w-5 h-5" />
        </div>
      </div>

      <div class="bg-white rounded-2xl border border-slate-200/80 p-4 flex items-center justify-between shadow-sm">
        <div>
          <p class="text-xs font-semibold text-slate-500 uppercase tracking-wider">Read</p>
          <p class="text-2xl font-extrabold text-slate-900 mt-1">{{ counts.read }}</p>
        </div>
        <div class="w-10 h-10 rounded-xl bg-slate-100 text-slate-600 flex items-center justify-center">
          <Eye class="w-5 h-5" />
        </div>
      </div>

      <div class="bg-white rounded-2xl border border-slate-200/80 p-4 flex items-center justify-between shadow-sm">
        <div>
          <p class="text-xs font-semibold text-emerald-600 uppercase tracking-wider">Replied</p>
          <p class="text-2xl font-extrabold text-slate-900 mt-1">{{ counts.replied }}</p>
        </div>
        <div class="w-10 h-10 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
          <CheckCircle2 class="w-5 h-5" />
        </div>
      </div>
    </div>

    <!-- Filter & Search Bar -->
    <div class="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-sm flex flex-col md:flex-row md:items-center justify-between gap-3">
      <div class="flex flex-wrap items-center gap-2">
        <button
          v-for="tab in [
            { key: 'all', label: 'All' },
            { key: 'new', label: 'Unread' },
            { key: 'read', label: 'Read' },
            { key: 'replied', label: 'Replied' }
          ]"
          :key="tab.key"
          @click="statusFilter = tab.key"
          :class="[
            'px-3.5 py-1.5 rounded-xl text-xs font-bold transition border',
            statusFilter === tab.key
              ? 'bg-slate-900 text-white border-slate-900 shadow-sm'
              : 'bg-slate-50 text-slate-600 border-slate-200 hover:bg-slate-100'
          ]"
        >
          {{ tab.label }}
        </button>
      </div>

      <div class="flex items-center gap-2">
        <div class="relative flex-1 md:w-72">
          <Search class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            v-model="searchQuery"
            type="text"
            placeholder="Search name, email, topic..."
            class="w-full pl-9 pr-3 py-2 text-sm bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-slate-900/10 focus:border-slate-400"
          />
        </div>
        <button
          @click="fetchMessages"
          :disabled="loading"
          class="p-2.5 rounded-xl border border-slate-200 bg-white hover:bg-slate-50 text-slate-600 transition"
          title="Refresh messages"
        >
          <RefreshCw :class="['w-4 h-4', loading ? 'animate-spin' : '']" />
        </button>
      </div>
    </div>

    <!-- Main Inbox Layout -->
    <div class="grid grid-cols-1 lg:grid-cols-12 gap-5">
      <!-- Left: Message List -->
      <div class="lg:col-span-5 bg-white rounded-2xl border border-slate-200/80 shadow-sm overflow-hidden flex flex-col max-h-[640px]">
        <div class="px-4 py-3 border-b border-slate-100 flex items-center justify-between bg-slate-50/70">
          <span class="text-xs font-bold uppercase tracking-wider text-slate-500">
            Inbox ({{ filteredMessages.length }})
          </span>
        </div>

        <div v-if="loading" class="p-10 flex flex-col items-center justify-center text-slate-400 gap-2">
          <Loader2 class="w-6 h-6 animate-spin" />
          <span class="text-xs font-medium">Loading messages...</span>
        </div>

        <div v-else-if="filteredMessages.length === 0" class="p-12 text-center text-slate-400">
          <MessageSquare class="w-9 h-9 mx-auto mb-2 opacity-40" />
          <p class="text-sm font-semibold text-slate-600">No messages found</p>
          <p class="text-xs mt-1">Customer inquiries from mobile & web will appear here.</p>
        </div>

        <div v-else class="divide-y divide-slate-100 overflow-y-auto">
          <button
            v-for="msg in filteredMessages"
            :key="msg._id"
            @click="selectMessage(msg)"
            :class="[
              'w-full text-left p-4 transition flex flex-col gap-1.5 hover:bg-slate-50',
              selected?._id === msg._id ? 'bg-slate-50 ring-1 ring-inset ring-slate-200' : ''
            ]"
          >
            <div class="flex items-center justify-between gap-2">
              <div class="flex items-center gap-2 min-w-0">
                <span
                  v-if="msg.status === 'new'"
                  class="w-2 h-2 rounded-full bg-indigo-600 flex-shrink-0"
                ></span>
                <span class="text-sm font-bold text-slate-900 truncate">{{ msg.name }}</span>
              </div>
              <span class="text-[11px] text-slate-400 flex-shrink-0">{{ formatDate(msg.createdAt) }}</span>
            </div>

            <div class="flex items-center gap-1.5 flex-wrap">
              <span class="px-2 py-0.5 rounded-md text-[10px] font-bold bg-slate-100 text-slate-700">
                {{ msg.topic }}
              </span>
              <span
                :class="[
                  'px-2 py-0.5 rounded-md text-[10px] font-bold border uppercase',
                  statusBadgeClass(msg.status)
                ]"
              >
                {{ msg.status }}
              </span>
              <span class="inline-flex items-center gap-1 text-[10px] font-medium text-slate-400 ml-auto">
                <Smartphone v-if="msg.source === 'mobile'" class="w-3 h-3" />
                <Globe v-else class="w-3 h-3" />
                {{ msg.source || 'mobile' }}
              </span>
            </div>

            <p class="text-xs text-slate-500 line-clamp-2 leading-relaxed">
              {{ msg.message }}
            </p>
          </button>
        </div>
      </div>

      <!-- Right: Message Detail -->
      <div class="lg:col-span-7 bg-white rounded-2xl border border-slate-200/80 shadow-sm p-6 flex flex-col justify-between min-h-[420px]">
        <div v-if="!selected" class="flex-1 flex flex-col items-center justify-center text-slate-400 py-16">
          <Inbox class="w-10 h-10 mb-2 opacity-40" />
          <p class="text-sm font-semibold text-slate-600">Select a message to read</p>
        </div>

        <template v-else>
          <div class="space-y-5">
            <!-- Top Row -->
            <div class="flex flex-wrap items-start justify-between gap-3 pb-4 border-b border-slate-100">
              <div>
                <div class="flex items-center gap-2 flex-wrap">
                  <h2 class="text-lg font-extrabold text-slate-900">{{ selected.name }}</h2>
                  <span
                    :class="[
                      'px-2.5 py-0.5 rounded-full text-[11px] font-bold border uppercase',
                      statusBadgeClass(selected.status)
                    ]"
                  >
                    {{ selected.status }}
                  </span>
                </div>
                <div class="flex flex-wrap items-center gap-3 mt-1.5 text-xs text-slate-500">
                  <a
                    :href="`mailto:${selected.email}`"
                    class="inline-flex items-center gap-1.5 hover:text-slate-900 font-medium"
                  >
                    <Mail class="w-3.5 h-3.5" />
                    {{ selected.email }}
                  </a>
                  <span v-if="selected.phone" class="inline-flex items-center gap-1.5">
                    <Phone class="w-3.5 h-3.5" />
                    {{ selected.phone }}
                  </span>
                  <span class="inline-flex items-center gap-1.5">
                    <Clock class="w-3.5 h-3.5" />
                    {{ formatDate(selected.createdAt) }}
                  </span>
                </div>
              </div>

              <button
                @click="removeMessage(selected)"
                class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold text-rose-600 bg-rose-50 hover:bg-rose-100 transition"
              >
                <Trash2 class="w-3.5 h-3.5" />
                Delete
              </button>
            </div>

            <!-- Topic & Source -->
            <div class="flex items-center gap-2">
              <span class="text-xs font-semibold text-slate-400 uppercase tracking-wider">Topic:</span>
              <span class="px-2.5 py-1 rounded-lg bg-slate-900 text-white text-xs font-bold">
                {{ selected.topic }}
              </span>
              <span class="px-2.5 py-1 rounded-lg bg-slate-100 text-slate-600 text-xs font-semibold inline-flex items-center gap-1">
                <Smartphone v-if="selected.source === 'mobile'" class="w-3.5 h-3.5" />
                <Globe v-else class="w-3.5 h-3.5" />
                {{ selected.source === 'web' ? 'Website' : 'Mobile App' }}
              </span>
            </div>

            <!-- Message Body -->
            <div class="bg-slate-50 border border-slate-200/80 rounded-2xl p-4 text-sm text-slate-800 leading-relaxed whitespace-pre-wrap">
              {{ selected.message }}
            </div>

            <!-- Status Actions -->
            <div class="flex flex-wrap items-center gap-2 pt-1">
              <span class="text-xs font-semibold text-slate-500 mr-1">Mark as:</span>
              <button
                v-for="s in ['new', 'read', 'replied']"
                :key="s"
                :disabled="updatingStatus"
                @click="setStatus(s)"
                :class="[
                  'px-3 py-1.5 rounded-xl text-xs font-bold capitalize border transition',
                  selected.status === s
                    ? 'bg-slate-900 text-white border-slate-900'
                    : 'bg-white text-slate-600 border-slate-200 hover:bg-slate-50'
                ]"
              >
                {{ s }}
              </button>
            </div>

            <!-- Admin Note -->
            <div class="pt-3 border-t border-slate-100 space-y-2">
              <label class="block text-xs font-bold uppercase tracking-wider text-slate-500">
                Internal Admin Note
              </label>
              <div class="flex gap-2">
                <input
                  v-model="adminNoteDraft"
                  type="text"
                  placeholder="Add a note (e.g. Replied via Telegram)..."
                  class="flex-1 px-3.5 py-2 text-sm bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-slate-900/10 focus:border-slate-400"
                />
                <button
                  @click="saveNote"
                  :disabled="savingNote"
                  class="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-slate-900 text-white text-xs font-bold hover:bg-slate-800 transition disabled:opacity-60"
                >
                  <Loader2 v-if="savingNote" class="w-3.5 h-3.5 animate-spin" />
                  <Save v-else class="w-3.5 h-3.5" />
                  Save
                </button>
              </div>
            </div>
          </div>
        </template>
      </div>
    </div>
  </div>
</template>
