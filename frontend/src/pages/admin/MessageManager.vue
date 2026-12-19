<script setup>
import { ref, computed, watch, nextTick, onMounted, onUnmounted } from 'vue'
import {
  MessageSquare,
  Search,
  RefreshCw,
  Mail,
  Phone,
  Smartphone,
  Globe,
  Clock,
  Trash2,
  Inbox,
  Send,
  UserCheck,
  User,
  Loader2,
  ExternalLink
} from 'lucide-vue-next'
import api from '../../api/axios'
import { useAuthStore } from '../../stores/auth'
import { useNotificationStore } from '../../stores/notification'
import { useUIStore } from '../../stores/ui'

const authStore = useAuthStore()
const notificationStore = useNotificationStore()
const ui = useUIStore()

const messages = ref([])
const counts = ref({ total: 0, new: 0, read: 0, replied: 0 })
const loading = ref(true)
const sseConnected = ref(false)
const statusFilter = ref('all')
const searchQuery = ref('')
const selected = ref(null)
const replyText = ref('')
const sendingReply = ref(false)
const threadEndRef = ref(null)
const avatarFailed = ref({})
let sseSource = null
let hasLoadedOnce = false

const scrollThreadToBottom = async () => {
  await nextTick()
  threadEndRef.value?.scrollIntoView({ behavior: 'smooth', block: 'end' })
}

const fetchMessages = async ({ silent = false } = {}) => {
  if (!silent) loading.value = true
  try {
    const { data } = await api.get('/contact')
    messages.value = data.messages || []
    counts.value = data.counts || { total: 0, new: 0, read: 0, replied: 0 }

    if (selected.value) {
      const updated = messages.value.find((m) => m._id === selected.value._id)
      selected.value = updated || messages.value[0] || null
    } else if (messages.value.length > 0) {
      selected.value = messages.value[0]
    }
    hasLoadedOnce = true
  } catch (err) {
    if (!silent) {
      ui.toast(err.response?.data?.message || 'Failed to load messages', 'error')
    }
  } finally {
    if (!silent) loading.value = false
  }
}

const initSSE = () => {
  if (sseSource || !authStore.token) return
  const baseURL = api.defaults.baseURL || '/api'
  sseSource = new EventSource(
    `${baseURL}/contact/stream?token=${encodeURIComponent(authStore.token)}`
  )

  sseSource.addEventListener('connected', () => {
    sseConnected.value = true
    if (hasLoadedOnce) {
      fetchMessages({ silent: true })
    }
  })

  sseSource.addEventListener('contact_created', (event) => {
    try {
      const msg = JSON.parse(event.data)
      if (!messages.value.some((m) => m._id === msg._id)) {
        messages.value.unshift(msg)
        counts.value.total += 1
        if (counts.value[msg.status] !== undefined) {
          counts.value[msg.status] += 1
        }
        if (!selected.value) {
          selected.value = msg
        }
      }
    } catch (_) {}
  })

  sseSource.addEventListener('contact_updated', (event) => {
    try {
      const updated = JSON.parse(event.data)
      const idx = messages.value.findIndex((m) => m._id === updated._id)
      if (idx !== -1) {
        const prevStatus = messages.value[idx].status
        if (prevStatus !== updated.status) {
          if (counts.value[prevStatus] !== undefined) {
            counts.value[prevStatus] = Math.max(0, counts.value[prevStatus] - 1)
          }
          if (counts.value[updated.status] !== undefined) {
            counts.value[updated.status] += 1
          }
        }
        messages.value[idx] = updated
      }
      if (selected.value?._id === updated._id) {
        selected.value = updated
        scrollThreadToBottom()
      }
    } catch (_) {}
  })

  sseSource.addEventListener('contact_deleted', (event) => {
    try {
      const payload = JSON.parse(event.data)
      const existing = messages.value.find((m) => m._id === payload._id)
      if (existing) {
        messages.value = messages.value.filter((m) => m._id !== payload._id)
        counts.value.total = Math.max(0, counts.value.total - 1)
        if (counts.value[existing.status] !== undefined) {
          counts.value[existing.status] = Math.max(0, counts.value[existing.status] - 1)
        }
        if (selected.value?._id === payload._id) {
          selected.value = messages.value[0] || null
        }
      }
    } catch (_) {}
  })

  sseSource.onerror = () => {
    sseConnected.value = false
  }
}

onMounted(() => {
  fetchMessages()
  initSSE()
})

onUnmounted(() => {
  if (sseSource) {
    sseSource.close()
    sseSource = null
  }
  sseConnected.value = false
})

// Fallback sync when a new contact notification arrives via notification SSE
watch(
  () => notificationStore.notifications[0],
  (latest) => {
    if (latest && latest.type === 'contact') {
      fetchMessages({ silent: true })
    }
  }
)

const selectMessage = async (msg) => {
  selected.value = msg
  scrollThreadToBottom()

  if (msg.status === 'new') {
    try {
      await api.patch(`/contact/${msg._id}`, { status: 'read' })
    } catch (_) {}
  }
}

const sendReply = async () => {
  const text = replyText.value.trim()
  if (!selected.value || !text || sendingReply.value) return

  sendingReply.value = true
  try {
    const { data } = await api.post(`/contact/${selected.value._id}/reply`, { text })
    selected.value = data
    const idx = messages.value.findIndex((m) => m._id === data._id)
    if (idx !== -1) messages.value[idx] = data
    replyText.value = ''
    ui.toast(
      data.user
        ? 'Reply sent & customer notified'
        : 'Reply saved (guest user)',
      'success'
    )
    scrollThreadToBottom()
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to send reply', 'error')
  } finally {
    sendingReply.value = false
  }
}

const handleReplyKeydown = (e) => {
  if (e.key === 'Enter' && !e.shiftKey) {
    e.preventDefault()
    sendReply()
  }
}

const removeMessage = async (msg) => {
  const ok = await ui.confirm(
    'Delete Conversation',
    `Delete message from ${displayName(msg)}? This cannot be undone.`
  )
  if (!ok) return

  try {
    await api.delete(`/contact/${msg._id}`)
    ui.toast('Message deleted', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to delete message', 'error')
  }
}

const displayName = (msg) => msg?.user?.fullName || msg?.name || 'Customer'

const hasAvatar = (msg) => {
  const img = msg?.user?.image
  return Boolean(
    img &&
    !img.includes('via.placeholder.com') &&
    !avatarFailed.value[msg._id]
  )
}

const initials = (msg) => {
  const name = displayName(msg).trim()
  const parts = name.split(/\s+/)
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
  return name.slice(0, 2).toUpperCase()
}

const formatTime = (iso) => {
  if (!iso) return ''
  return new Date(iso).toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  })
}

const statusDotClass = (status) => {
  if (status === 'new') return 'bg-indigo-600'
  if (status === 'replied') return 'bg-emerald-500'
  return 'bg-slate-300'
}

const statusPillClass = (status) => {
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
      m.user?.fullName?.toLowerCase().includes(q) ||
      m.email?.toLowerCase().includes(q) ||
      m.phone?.toLowerCase().includes(q) ||
      m.topic?.toLowerCase().includes(q) ||
      m.message?.toLowerCase().includes(q)
    )
  })
})
</script>

<template>
  <div class="space-y-4">
    <!-- Compact Top Bar -->
    <div class="bg-white rounded-2xl border border-slate-200/80 px-4 py-3 shadow-sm flex flex-col lg:flex-row lg:items-center justify-between gap-3">
      <div class="flex flex-wrap items-center gap-2">
        <button
          v-for="tab in [
            { key: 'all', label: 'All', count: counts.total },
            { key: 'new', label: 'Unread', count: counts.new },
            { key: 'read', label: 'Read', count: counts.read },
            { key: 'replied', label: 'Replied', count: counts.replied }
          ]"
          :key="tab.key"
          @click="statusFilter = tab.key"
          :class="[
            'inline-flex items-center gap-2 px-3.5 py-1.5 rounded-xl text-xs font-bold transition border',
            statusFilter === tab.key
              ? 'bg-slate-900 text-white border-slate-900 shadow-sm'
              : 'bg-slate-50 text-slate-600 border-slate-200 hover:bg-slate-100'
          ]"
        >
          <span>{{ tab.label }}</span>
          <span
            :class="[
              'px-1.5 py-0.5 rounded-md text-[10px] font-extrabold leading-none',
              statusFilter === tab.key
                ? 'bg-white/20 text-white'
                : 'bg-slate-200/80 text-slate-700'
            ]"
          >
            {{ tab.count }}
          </span>
        </button>

        <span
          v-if="sseConnected"
          class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-bold bg-emerald-50 text-emerald-700 border border-emerald-200 ml-1"
        >
          <span class="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse"></span>
          Live
        </span>
      </div>

      <div class="flex items-center gap-2">
        <div class="relative flex-1 lg:w-72">
          <Search class="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            v-model="searchQuery"
            type="text"
            placeholder="Search customer, email, topic..."
            class="w-full pl-9 pr-3 py-2 text-xs sm:text-sm bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-slate-900/10 focus:border-slate-400"
          />
        </div>
        <button
          @click="fetchMessages"
          :disabled="loading"
          class="p-2.5 rounded-xl border border-slate-200 bg-white hover:bg-slate-50 text-slate-600 transition"
          title="Refresh"
        >
          <RefreshCw :class="['w-4 h-4', loading ? 'animate-spin' : '']" />
        </button>
      </div>
    </div>

    <!-- Clean Split Inbox -->
    <div class="grid grid-cols-1 lg:grid-cols-12 gap-4 lg:h-[calc(100vh-215px)] min-h-[540px]">
      <!-- Left Pane: Conversations -->
      <div class="lg:col-span-4 bg-white rounded-2xl border border-slate-200/80 shadow-sm overflow-hidden flex flex-col">
        <div class="px-4 py-3 border-b border-slate-100 flex items-center justify-between bg-slate-50/60">
          <span class="text-xs font-bold uppercase tracking-wider text-slate-500">
            Conversations ({{ filteredMessages.length }})
          </span>
        </div>

        <div v-if="loading" class="flex-1 flex flex-col items-center justify-center text-slate-400 gap-2 p-8">
          <Loader2 class="w-6 h-6 animate-spin" />
          <span class="text-xs font-medium">Loading inbox...</span>
        </div>

        <div v-else-if="filteredMessages.length === 0" class="flex-1 flex flex-col items-center justify-center text-slate-400 p-8 text-center">
          <MessageSquare class="w-9 h-9 mb-2 opacity-35" />
          <p class="text-sm font-semibold text-slate-600">No messages</p>
          <p class="text-xs mt-1">Customer messages from mobile & web will appear here.</p>
        </div>

        <div v-else class="flex-1 overflow-y-auto divide-y divide-slate-100">
          <button
            v-for="msg in filteredMessages"
            :key="msg._id"
            @click="selectMessage(msg)"
            :class="[
              'w-full text-left p-3.5 transition flex items-start gap-3 hover:bg-slate-50/90',
              selected?._id === msg._id ? 'bg-slate-50 border-l-2 border-l-slate-900' : 'border-l-2 border-l-transparent'
            ]"
          >
            <!-- Avatar -->
            <div class="relative flex-shrink-0">
              <div
                :class="[
                  'w-10 h-10 rounded-full flex items-center justify-center text-xs font-extrabold overflow-hidden',
                  msg.user
                    ? 'bg-slate-900 text-white'
                    : 'bg-slate-100 text-slate-600 border border-slate-200'
                ]"
              >
                <img
                  v-if="hasAvatar(msg)"
                  :src="msg.user.image"
                  :alt="displayName(msg)"
                  class="w-full h-full object-cover"
                  @error="avatarFailed[msg._id] = true"
                />
                <span v-else>{{ initials(msg) }}</span>
              </div>
              <span
                :class="[
                  'absolute -bottom-0.5 -right-0.5 w-3 h-3 rounded-full border-2 border-white',
                  statusDotClass(msg.status)
                ]"
              ></span>
            </div>

            <!-- Summary -->
            <div class="min-w-0 flex-1">
              <div class="flex items-center justify-between gap-2">
                <p class="text-sm font-bold text-slate-900 truncate">{{ displayName(msg) }}</p>
                <span class="text-[10px] text-slate-400 flex-shrink-0">{{ formatTime(msg.createdAt) }}</span>
              </div>

              <div class="flex items-center gap-1.5 mt-1 flex-wrap">
                <span
                  :class="[
                    'inline-flex items-center gap-1 px-1.5 py-0.5 rounded text-[10px] font-bold',
                    msg.user
                      ? 'bg-indigo-50 text-indigo-700'
                      : 'bg-slate-100 text-slate-500'
                  ]"
                >
                  <UserCheck v-if="msg.user" class="w-2.5 h-2.5" />
                  <User v-else class="w-2.5 h-2.5" />
                  {{ msg.user ? 'Account' : 'Guest' }}
                </span>
                <span class="px-1.5 py-0.5 rounded bg-slate-100 text-slate-600 text-[10px] font-semibold truncate max-w-[130px]">
                  {{ msg.topic }}
                </span>
              </div>

              <p class="text-xs text-slate-500 truncate mt-1.5">
                {{ msg.message }}
              </p>
            </div>
          </button>
        </div>
      </div>

      <!-- Right Pane: Thread + Reply -->
      <div class="lg:col-span-8 bg-white rounded-2xl border border-slate-200/80 shadow-sm flex flex-col overflow-hidden">
        <div v-if="!selected" class="flex-1 flex flex-col items-center justify-center text-slate-400 p-10">
          <Inbox class="w-11 h-11 mb-2 opacity-30" />
          <p class="text-sm font-semibold text-slate-600">Select a conversation</p>
          <p class="text-xs mt-1">Read customer details and reply directly.</p>
        </div>

        <template v-else>
          <!-- Conversation Header -->
          <div class="px-5 py-4 border-b border-slate-100 flex flex-wrap items-center justify-between gap-3 bg-slate-50/50">
            <div class="flex items-center gap-3 min-w-0">
              <div
                :class="[
                  'w-11 h-11 rounded-full flex items-center justify-center text-sm font-extrabold flex-shrink-0 overflow-hidden',
                  selected.user
                    ? 'bg-slate-900 text-white'
                    : 'bg-slate-100 text-slate-600 border border-slate-200'
                ]"
              >
                <img
                  v-if="hasAvatar(selected)"
                  :src="selected.user.image"
                  :alt="displayName(selected)"
                  class="w-full h-full object-cover"
                  @error="avatarFailed[selected._id] = true"
                />
                <span v-else>{{ initials(selected) }}</span>
              </div>
              <div class="min-w-0">
                <div class="flex items-center gap-2 flex-wrap">
                  <h2 class="text-base font-extrabold text-slate-900 truncate">
                    {{ displayName(selected) }}
                  </h2>
                  <span
                    :class="[
                      'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-bold',
                      selected.user
                        ? 'bg-indigo-50 text-indigo-700 border border-indigo-200'
                        : 'bg-slate-100 text-slate-600 border border-slate-200'
                    ]"
                  >
                    <UserCheck v-if="selected.user" class="w-3 h-3" />
                    <User v-else class="w-3 h-3" />
                    {{ selected.user ? 'Registered Account' : 'Guest' }}
                  </span>
                  <span
                    :class="[
                      'px-2 py-0.5 rounded-full text-[10px] font-bold uppercase border',
                      statusPillClass(selected.status)
                    ]"
                  >
                    {{ selected.status }}
                  </span>
                </div>

                <div class="flex flex-wrap items-center gap-3 mt-1 text-xs text-slate-500">
                  <a
                    :href="`mailto:${selected.email}`"
                    class="inline-flex items-center gap-1 hover:text-slate-900 font-medium"
                  >
                    <Mail class="w-3.5 h-3.5" />
                    {{ selected.email }}
                  </a>
                  <span v-if="selected.phone" class="inline-flex items-center gap-1">
                    <Phone class="w-3.5 h-3.5" />
                    {{ selected.phone }}
                  </span>
                  <span class="inline-flex items-center gap-1">
                    <Smartphone v-if="selected.source === 'mobile'" class="w-3.5 h-3.5" />
                    <Globe v-else class="w-3.5 h-3.5" />
                    {{ selected.source === 'web' ? 'Website' : 'Mobile App' }}
                  </span>
                </div>
              </div>
            </div>

            <div class="flex items-center gap-2">
              <a
                :href="`mailto:${selected.email}?subject=Re: ${encodeURIComponent(selected.topic)}`"
                class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold text-slate-700 bg-white border border-slate-200 hover:bg-slate-50 transition"
                title="Open in Email App"
              >
                <ExternalLink class="w-3.5 h-3.5" />
                Email
              </a>
              <button
                @click="removeMessage(selected)"
                class="p-2 rounded-xl text-rose-600 bg-rose-50 hover:bg-rose-100 transition"
                title="Delete message"
              >
                <Trash2 class="w-4 h-4" />
              </button>
            </div>
          </div>

          <!-- Chat Thread -->
          <div class="flex-1 overflow-y-auto p-5 space-y-4 bg-slate-50/30">
            <!-- Topic Banner -->
            <div class="flex items-center justify-center">
              <span class="px-3 py-1 rounded-full bg-slate-100 text-slate-600 text-[11px] font-bold border border-slate-200/80">
                Topic: {{ selected.topic }} · {{ formatTime(selected.createdAt) }}
              </span>
            </div>

            <!-- Customer Message Bubble -->
            <div class="flex items-end gap-2.5 max-w-[85%]">
              <div class="w-7 h-7 rounded-full bg-slate-200 text-slate-700 flex items-center justify-center text-[10px] font-extrabold flex-shrink-0 overflow-hidden">
                <img
                  v-if="hasAvatar(selected)"
                  :src="selected.user.image"
                  :alt="displayName(selected)"
                  class="w-full h-full object-cover"
                  @error="avatarFailed[selected._id] = true"
                />
                <span v-else>{{ initials(selected) }}</span>
              </div>
              <div class="bg-white border border-slate-200/90 rounded-2xl rounded-bl-md px-4 py-3 shadow-sm">
                <p class="text-[11px] font-bold text-slate-500 mb-1">
                  {{ selected.name }}
                  <span v-if="selected.user && selected.user.fullName && selected.user.fullName !== selected.name" class="font-normal text-slate-400">
                    ({{ selected.user.fullName }})
                  </span>
                </p>
                <p class="text-sm text-slate-800 leading-relaxed whitespace-pre-wrap">{{ selected.message }}</p>
              </div>
            </div>

            <!-- Admin Replies -->
            <div
              v-for="reply in selected.replies || []"
              :key="reply._id"
              class="flex flex-col items-end"
            >
              <div class="max-w-[85%] bg-slate-900 text-white rounded-2xl rounded-br-md px-4 py-3 shadow-sm">
                <p class="text-[10px] font-bold text-slate-300 mb-1">
                  {{ reply.senderName || 'Support' }}
                </p>
                <p class="text-sm leading-relaxed whitespace-pre-wrap">{{ reply.text }}</p>
              </div>
              <span class="text-[10px] text-slate-400 mt-1 px-1 flex items-center gap-1">
                <Clock class="w-2.5 h-2.5" />
                {{ formatTime(reply.createdAt) }}
              </span>
            </div>

            <div ref="threadEndRef"></div>
          </div>

          <!-- Reply Composer -->
          <div class="p-4 border-t border-slate-100 bg-white">
            <div class="flex items-end gap-2.5">
              <textarea
                v-model="replyText"
                @keydown="handleReplyKeydown"
                rows="2"
                :placeholder="selected.user
                  ? `Reply to ${displayName(selected)} (sends notification to their account)...`
                  : `Write a reply to ${displayName(selected)} (guest)...`"
                class="flex-1 px-3.5 py-2.5 text-sm bg-slate-50 border border-slate-200 rounded-xl resize-none focus:outline-none focus:ring-2 focus:ring-slate-900/10 focus:border-slate-400"
              ></textarea>
              <button
                @click="sendReply"
                :disabled="sendingReply || !replyText.trim()"
                class="inline-flex items-center gap-1.5 px-4 py-3 rounded-xl bg-slate-900 text-white text-xs font-bold hover:bg-slate-800 transition disabled:opacity-50 disabled:cursor-not-allowed flex-shrink-0"
              >
                <Loader2 v-if="sendingReply" class="w-4 h-4 animate-spin" />
                <Send v-else class="w-4 h-4" />
                Reply
              </button>
            </div>
          </div>
        </template>
      </div>
    </div>
  </div>
</template>
