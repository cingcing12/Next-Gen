<script setup>
import { ref, computed, onMounted, onUnmounted, watch } from 'vue'
import {
  History,
  Search,
  RefreshCw,
  Trash2,
  PlusCircle,
  Pencil,
  Trash,
  Package,
  Tags,
  Truck,
  Users,
  MessageSquare,
  LayoutTemplate,
  ShoppingBag,
  Clock,
  ChevronLeft,
  ChevronRight,
  Loader2,
  Eye,
  X
} from 'lucide-vue-next'
import api from '../../api/axios'
import { useAuthStore } from '../../stores/auth'
import { useUIStore } from '../../stores/ui'

const authStore = useAuthStore()
const ui = useUIStore()

const logs = ref([])
const counts = ref({ all: 0, create: 0, update: 0, delete: 0 })
const loading = ref(true)
const sseConnected = ref(false)
const actionFilter = ref('all') // all | create | update | delete
const resourceFilter = ref('all')
const searchQuery = ref('')
const page = ref(1)
const totalPages = ref(1)
const totalLogs = ref(0)
const selectedLog = ref(null)
let sseSource = null

const fetchLogs = async ({ silent = false } = {}) => {
  if (!silent) loading.value = true
  try {
    const params = { page: page.value, limit: 30 }
    if (actionFilter.value !== 'all') params.action = actionFilter.value
    if (resourceFilter.value !== 'all') params.resource = resourceFilter.value
    if (searchQuery.value.trim()) params.search = searchQuery.value.trim()

    const { data } = await api.get('/admin-logs', { params })
    logs.value = data.logs || []
    counts.value = data.counts || { all: 0, create: 0, update: 0, delete: 0 }
    totalPages.value = data.pages || 1
    totalLogs.value = data.total || 0
  } catch (err) {
    if (!silent) {
      ui.toast(err.response?.data?.message || 'Failed to load activity logs', 'error')
    }
  } finally {
    if (!silent) loading.value = false
  }
}

const initSSE = () => {
  if (sseSource || !authStore.token) return
  const baseURL = api.defaults.baseURL || '/api'
  sseSource = new EventSource(
    `${baseURL}/admin-logs/stream?token=${encodeURIComponent(authStore.token)}`
  )

  sseSource.addEventListener('connected', () => {
    sseConnected.value = true
  })

  sseSource.addEventListener('admin_log_created', (event) => {
    try {
      const log = JSON.parse(event.data)
      counts.value.all += 1
      if (counts.value[log.action] !== undefined) {
        counts.value[log.action] += 1
      }
      const matchesAction = actionFilter.value === 'all' || actionFilter.value === log.action
      const matchesResource = resourceFilter.value === 'all' || resourceFilter.value === log.resource
      const q = searchQuery.value.trim().toLowerCase()
      const matchesSearch =
        !q ||
        log.summary?.toLowerCase().includes(q) ||
        log.adminName?.toLowerCase().includes(q) ||
        log.targetLabel?.toLowerCase().includes(q)

      if (page.value === 1 && matchesAction && matchesResource && matchesSearch) {
        if (!logs.value.some((l) => l._id === log._id)) {
          logs.value.unshift(log)
          if (logs.value.length > 30) logs.value.pop()
          totalLogs.value += 1
        }
      }
    } catch (_) {}
  })

  sseSource.onerror = () => {
    sseConnected.value = false
  }
}

onMounted(() => {
  fetchLogs()
  initSSE()
})

onUnmounted(() => {
  if (sseSource) {
    sseSource.close()
    sseSource = null
  }
  sseConnected.value = false
})

watch([actionFilter, resourceFilter], () => {
  page.value = 1
  fetchLogs()
})

let searchTimer = null
watch(searchQuery, () => {
  clearTimeout(searchTimer)
  searchTimer = setTimeout(() => {
    page.value = 1
    fetchLogs()
  }, 250)
})

const goToPage = (p) => {
  if (p < 1 || p > totalPages.value || p === page.value) return
  page.value = p
  fetchLogs()
}

const clearAllLogs = async () => {
  const ok = await ui.confirm(
    'Clear Activity Logs',
    'Delete all recorded admin history logs? This cannot be undone.',
    'danger'
  )
  if (!ok) return

  try {
    await api.delete('/admin-logs')
    logs.value = []
    counts.value = { all: 0, create: 0, update: 0, delete: 0 }
    totalLogs.value = 0
    totalPages.value = 1
    page.value = 1
    ui.toast('Activity logs cleared', 'info')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to clear logs', 'error')
  }
}

const actionMeta = (action) => {
  if (action === 'create') {
    return {
      label: 'Created',
      icon: PlusCircle,
      badge: 'bg-emerald-50 text-emerald-700 border-emerald-200'
    }
  }
  if (action === 'delete') {
    return {
      label: 'Deleted',
      icon: Trash,
      badge: 'bg-rose-50 text-rose-700 border-rose-200'
    }
  }
  return {
    label: 'Updated',
    icon: Pencil,
    badge: 'bg-blue-50 text-blue-700 border-blue-200'
  }
}

const resourceIcon = (resource) => {
  switch (resource) {
    case 'product': return ShoppingBag
    case 'category': return Tags
    case 'order': return Package
    case 'shipping': return Truck
    case 'user': return Users
    case 'message': return MessageSquare
    case 'content': return LayoutTemplate
    default: return History
  }
}

const formatDateTime = (iso) => {
  if (!iso) return '—'
  return new Date(iso).toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit'
  })
}

const adminInitials = (log) => {
  const name = (log.admin?.fullName || log.adminName || 'A').trim()
  const parts = name.split(/\s+/)
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
  return name.slice(0, 2).toUpperCase()
}

const RESOURCE_OPTIONS = [
  { value: 'all', label: 'All Resources' },
  { value: 'product', label: 'Products' },
  { value: 'category', label: 'Categories' },
  { value: 'order', label: 'Orders' },
  { value: 'shipping', label: 'Shipping' },
  { value: 'user', label: 'Users' },
  { value: 'message', label: 'Messages' },
  { value: 'content', label: 'Content' }
]
</script>

<template>
  <div class="space-y-5">
    <!-- Header -->
    <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
      <div>
        <h1 class="text-2xl sm:text-3xl font-extrabold text-slate-900 tracking-tight flex items-center gap-2.5">
          <History class="w-7 h-7 text-blue-600" />
          <span>Activity Logs</span>
          <span
            v-if="sseConnected"
            class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-emerald-50 text-emerald-700 border border-emerald-200"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse"></span>
            Live
          </span>
        </h1>
        <p class="text-sm text-slate-500 mt-1">
          Audit trail of all admin create, update, and delete actions.
        </p>
      </div>

      <div class="flex items-center gap-2.5">
        <button
          @click="fetchLogs()"
          :disabled="loading"
          class="inline-flex items-center gap-2 px-3.5 py-2 rounded-xl bg-white border border-slate-200 hover:bg-slate-50 text-slate-700 text-xs font-semibold shadow-xs transition cursor-pointer disabled:opacity-50"
        >
          <RefreshCw :class="['w-3.5 h-3.5', loading ? 'animate-spin' : '']" />
          <span>Refresh</span>
        </button>
        <button
          v-if="counts.all > 0"
          @click="clearAllLogs"
          class="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-rose-50 hover:bg-rose-100 border border-rose-200 text-rose-600 text-xs font-semibold transition cursor-pointer"
        >
          <Trash2 class="w-3.5 h-3.5" />
          <span>Clear Logs</span>
        </button>
      </div>
    </div>

    <!-- Filter Bar -->
    <div class="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs flex flex-col lg:flex-row lg:items-center justify-between gap-3">
      <div class="flex flex-wrap items-center gap-2">
        <button
          v-for="tab in [
            { key: 'all', label: 'All', count: counts.all },
            { key: 'create', label: 'Created', count: counts.create },
            { key: 'update', label: 'Updated', count: counts.update },
            { key: 'delete', label: 'Deleted', count: counts.delete }
          ]"
          :key="tab.key"
          @click="actionFilter = tab.key"
          :class="[
            'inline-flex items-center gap-2 px-3.5 py-1.5 rounded-xl text-xs font-bold transition border cursor-pointer',
            actionFilter === tab.key
              ? 'bg-indigo-600 text-white border-indigo-600 shadow-xs'
              : 'bg-slate-50 text-slate-600 border-slate-200 hover:bg-slate-100'
          ]"
        >
          <span>{{ tab.label }}</span>
          <span
            :class="[
              'px-1.5 py-0.5 rounded-md text-[10px] font-extrabold leading-none',
              actionFilter === tab.key ? 'bg-white/20 text-white' : 'bg-slate-200/80 text-slate-700'
            ]"
          >
            {{ tab.count }}
          </span>
        </button>
      </div>

      <div class="flex flex-wrap items-center gap-2.5">
        <select
          v-model="resourceFilter"
          class="px-3 py-2 bg-slate-50 border border-slate-200 rounded-xl text-xs font-semibold text-slate-700 outline-none focus:border-blue-500 cursor-pointer"
        >
          <option v-for="opt in RESOURCE_OPTIONS" :key="opt.value" :value="opt.value">
            {{ opt.label }}
          </option>
        </select>

        <div class="relative flex-1 sm:w-64">
          <Search class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            v-model="searchQuery"
            type="text"
            placeholder="Search admin, item, action..."
            class="w-full pl-9 pr-3 py-2 text-xs sm:text-sm bg-slate-50 border border-slate-200 rounded-xl outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15"
          />
        </div>
      </div>
    </div>

    <!-- Logs Table -->
    <div class="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
      <div v-if="loading" class="p-14 flex flex-col items-center justify-center text-slate-400 gap-2">
        <Loader2 class="w-6 h-6 animate-spin text-blue-600" />
        <span class="text-xs font-medium">Loading activity logs...</span>
      </div>

      <div v-else-if="logs.length === 0" class="p-16 text-center text-slate-400">
        <History class="w-10 h-10 mx-auto mb-2.5 opacity-30" />
        <p class="text-sm font-semibold text-slate-600">No activity recorded yet</p>
        <p class="text-xs mt-1">Admin create, update, and delete actions will appear here.</p>
      </div>

      <div v-else class="overflow-x-auto">
        <table class="w-full text-left text-sm">
          <thead class="text-[11px] uppercase font-bold tracking-wider text-slate-400 bg-slate-50/70 border-b border-slate-100">
            <tr>
              <th class="py-3.5 px-5">Admin</th>
              <th class="py-3.5 px-4">Action</th>
              <th class="py-3.5 px-4">Resource</th>
              <th class="py-3.5 px-4">Summary</th>
              <th class="py-3.5 px-4">Time</th>
              <th class="py-3.5 px-5 text-right">Details</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <tr
              v-for="log in logs"
              :key="log._id"
              @click="selectedLog = log"
              class="hover:bg-slate-50/80 transition-colors cursor-pointer"
            >
              <td class="py-3.5 px-5 whitespace-nowrap">
                <div class="flex items-center gap-2.5">
                  <div class="w-8 h-8 rounded-full bg-slate-900 text-white text-[11px] font-bold flex items-center justify-center overflow-hidden shrink-0">
                    <img
                      v-if="log.admin?.image && !log.admin.image.includes('via.placeholder.com')"
                      :src="log.admin.image"
                      :alt="log.adminName"
                      referrerpolicy="no-referrer"
                      class="w-full h-full object-cover"
                    />
                    <span v-else>{{ adminInitials(log) }}</span>
                  </div>
                  <div class="min-w-0">
                    <p class="text-xs font-bold text-slate-900 truncate">{{ log.admin?.fullName || log.adminName }}</p>
                    <p class="text-[10px] text-slate-400 truncate">{{ log.admin?.email || log.adminEmail }}</p>
                  </div>
                </div>
              </td>

              <td class="py-3.5 px-4 whitespace-nowrap">
                <span
                  :class="['inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold border', actionMeta(log.action).badge]"
                >
                  <component :is="actionMeta(log.action).icon" class="w-3 h-3" />
                  {{ actionMeta(log.action).label }}
                </span>
              </td>

              <td class="py-3.5 px-4 whitespace-nowrap">
                <span class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-slate-100 text-slate-700 text-[11px] font-semibold capitalize">
                  <component :is="resourceIcon(log.resource)" class="w-3.5 h-3.5 text-slate-500" />
                  {{ log.resource }}
                </span>
              </td>

              <td class="py-3.5 px-4 max-w-md">
                <p class="text-xs font-medium text-slate-800 truncate">{{ log.summary }}</p>
                <p v-if="log.targetId" class="text-[10px] font-mono text-slate-400 mt-0.5">ID: {{ log.targetId }}</p>
              </td>

              <td class="py-3.5 px-4 whitespace-nowrap text-xs text-slate-500">
                <span class="inline-flex items-center gap-1">
                  <Clock class="w-3 h-3 text-slate-400" />
                  {{ formatDateTime(log.createdAt) }}
                </span>
              </td>

              <td class="py-3.5 px-5 text-right whitespace-nowrap">
                <button
                  type="button"
                  @click.stop="selectedLog = log"
                  class="p-1.5 rounded-lg text-slate-400 hover:text-blue-600 hover:bg-blue-50 transition cursor-pointer"
                  title="Inspect log"
                >
                  <Eye class="w-4 h-4" />
                </button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Pagination -->
      <div v-if="totalPages > 1" class="px-5 py-3 border-t border-slate-100 bg-slate-50/50 flex items-center justify-between text-xs text-slate-500">
        <span>Page {{ page }} of {{ totalPages }} ({{ totalLogs }} logs)</span>
        <div class="flex items-center gap-1.5">
          <button
            @click="goToPage(page - 1)"
            :disabled="page <= 1"
            class="p-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 disabled:opacity-40 cursor-pointer"
          >
            <ChevronLeft class="w-4 h-4" />
          </button>
          <button
            @click="goToPage(page + 1)"
            :disabled="page >= totalPages"
            class="p-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 disabled:opacity-40 cursor-pointer"
          >
            <ChevronRight class="w-4 h-4" />
          </button>
        </div>
      </div>
    </div>

    <!-- Log Detail Modal -->
    <div
      v-if="selectedLog"
      class="fixed inset-0 z-[100] bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4"
      @click.self="selectedLog = null"
    >
      <div class="bg-white rounded-2xl border border-slate-200 shadow-2xl w-full max-w-lg p-6 space-y-4">
        <div class="flex items-start justify-between gap-3 pb-3 border-b border-slate-100">
          <div>
            <div class="flex items-center gap-2">
              <span
                :class="['inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-bold border', actionMeta(selectedLog.action).badge]"
              >
                <component :is="actionMeta(selectedLog.action).icon" class="w-3 h-3" />
                {{ actionMeta(selectedLog.action).label }}
              </span>
              <span class="px-2 py-0.5 rounded-md bg-slate-100 text-slate-700 text-[11px] font-semibold capitalize">
                {{ selectedLog.resource }}
              </span>
            </div>
            <h3 class="text-base font-bold text-slate-900 mt-2">{{ selectedLog.summary }}</h3>
          </div>
          <button
            @click="selectedLog = null"
            class="p-1.5 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-100 cursor-pointer"
          >
            <X class="w-4 h-4" />
          </button>
        </div>

        <div class="grid grid-cols-2 gap-3 text-xs">
          <div class="bg-slate-50 rounded-xl p-3 border border-slate-100">
            <p class="text-[10px] font-bold uppercase text-slate-400">Admin</p>
            <p class="font-semibold text-slate-900 mt-0.5">{{ selectedLog.admin?.fullName || selectedLog.adminName }}</p>
            <p class="text-slate-500 text-[11px]">{{ selectedLog.admin?.email || selectedLog.adminEmail }}</p>
          </div>
          <div class="bg-slate-50 rounded-xl p-3 border border-slate-100">
            <p class="text-[10px] font-bold uppercase text-slate-400">Timestamp</p>
            <p class="font-semibold text-slate-900 mt-0.5">{{ formatDateTime(selectedLog.createdAt) }}</p>
            <p v-if="selectedLog.ip" class="text-slate-500 text-[11px] font-mono">IP: {{ selectedLog.ip }}</p>
          </div>
        </div>

        <div v-if="selectedLog.targetId || selectedLog.targetLabel" class="bg-slate-50 rounded-xl p-3 border border-slate-100 text-xs">
          <p class="text-[10px] font-bold uppercase text-slate-400">Target</p>
          <p class="font-semibold text-slate-900 mt-0.5">{{ selectedLog.targetLabel || '—' }}</p>
          <p v-if="selectedLog.targetId" class="text-slate-500 font-mono text-[11px] mt-0.5">ID: {{ selectedLog.targetId }}</p>
        </div>

        <div v-if="selectedLog.details" class="space-y-1.5">
          <p class="text-[10px] font-bold uppercase text-slate-400">Payload Details</p>
          <pre class="bg-slate-900 text-slate-100 rounded-xl p-3.5 text-[11px] font-mono overflow-x-auto max-h-52">{{ JSON.stringify(selectedLog.details, null, 2) }}</pre>
        </div>
      </div>
    </div>
  </div>
</template>
