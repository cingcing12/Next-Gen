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
const loading = ref(true)
const sseConnected = ref(false)
const statusFilter = ref('all')
const searchQuery = ref('')
const selectedKey = ref(null)
const replyTargetId = ref(null)
const replyText = ref('')
const sendingReply = ref(false)
const threadEndRef = ref(null)
const avatarFailed = ref({})
let sseSource = null
let hasLoadedOnce = false

const getGroupKey = (msg) => {
  if (msg?.user?._id) return `user:${msg.user._id}`
  const email = (msg?.email || '').trim().toLowerCase()
  if (email) return `guest:${email}`
  return `guest:${msg?._id || Math.random()}`
}

const conversations = computed(() => {
  const map = new Map()

  for (const msg of messages.value) {
    const key = getGroupKey(msg)
    if (!map.has(key)) {
      map.set(key, [])
    }
    map.get(key).push(msg)
  }

  const list = []
  for (const [key, rawItems] of map.entries()) {
    const items = [...rawItems].sort(
      (a, b) => new Date(a.createdAt) - new Date(b.createdAt)
    )
    const latest = items[items.length - 1]
    const userObj = items.find((m) => m.user)?.user || null
    const unreadCount = items.filter((m) => m.status === 'new').length
    const status =
      unreadCount > 0
        ? 'new'
        : latest.status === 'replied'
          ? 'replied'
          : 'read'

    list.push({
      key,
      items,
      latest,
      user: userObj,
      name: userObj?.fullName || latest.name || 'Customer',
      email: userObj?.email || latest.email || '',
      phone: latest.phone || items.find((m) => m.phone)?.phone || '',
      source: latest.source || 'mobile',
      topics: [...new Set(items.map((m) => m.topic).filter(Boolean))],
      unreadCount,
      status,
      latestAt: latest.createdAt
    })
  }

  return list.sort((a, b) => new Date(b.latestAt) - new Date(a.latestAt))
})

const counts = computed(() => ({
  total: conversations.value.length,
  new: conversations.value.filter((c) => c.status === 'new').length,
  read: conversations.value.filter((c) => c.status === 'read').length,
  replied: conversations.value.filter((c) => c.status === 'replied').length
}))

const filteredConversations = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  return conversations.value.filter((c) => {
    const matchStatus = statusFilter.value === 'all' || c.status === statusFilter.value
    if (!matchStatus) return false
    if (!q) return true
    return (
      c.name?.toLowerCase().includes(q) ||
      c.email?.toLowerCase().includes(q) ||
      c.phone?.toLowerCase().includes(q) ||
      c.topics.some((t) => t.toLowerCase().includes(q)) ||
      c.items.some((m) => m.message?.toLowerCase().includes(q))
    )
  })
})

const selectedConversation = computed(() => {
  if (!conversations.value.length) return null
  return (
    conversations.value.find((c) => c.key === selectedKey.value) ||
    filteredConversations.value[0] ||
    conversations.value[0]
  )
})

const activeReplyTarget = computed(() => {
  const conv = selectedConversation.value
  if (!conv) return null
  return (
    conv.items.find((m) => m._id === replyTargetId.value) || conv.latest
  )
})

watch(
  selectedConversation,
  (conv) => {
    if (!conv) {
      replyTargetId.value = null
      return
    }
    if (!conv.items.some((m) => m._id === replyTargetId.value)) {
      replyTargetId.value = conv.latest._id
    }
  },
  { immediate: true }
)

const scrollThreadToBottom = async () => {
  await nextTick()
  threadEndRef.value?.scrollIntoView({ behavior: 'smooth', block: 'end' })
}

const fetchMessages = async ({ silent = false } = {}) => {
  if (!silent) loading.value = true
  try {
    const { data } = await api.get('/contact')
    messages.value = data.messages || []
    avatarFailed.value = {}
    if (!selectedKey.value && conversations.value.length > 0) {
      selectedKey.value = conversations.value[0].key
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
        const key = getGroupKey(msg)
        if (!selectedKey.value) {
          selectedKey.value = key
        } else if (selectedKey.value === key) {
          replyTargetId.value = msg._id
          scrollThreadToBottom()
        }
      }
    } catch (_) {}
  })

  sseSource.addEventListener('contact_updated', (event) => {
    try {
      const updated = JSON.parse(event.data)
      const idx = messages.value.findIndex((m) => m._id === updated._id)
      if (idx !== -1) {
        messages.value[idx] = updated
      }
      if (selectedConversation.value?.items.some((m) => m._id === updated._id)) {
        scrollThreadToBottom()
      }
    } catch (_) {}
  })

  sseSource.addEventListener('contact_deleted', (event) => {
    try {
      const payload = JSON.parse(event.data)
      messages.value = messages.value.filter((m) => m._id !== payload._id)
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

watch(
  () => notificationStore.notifications[0],
  (latest) => {
    if (latest && latest.type === 'contact') {
      fetchMessages({ silent: true })
    }
  }
)

const selectConversation = async (conv) => {
  selectedKey.value = conv.key
  replyTargetId.value = conv.latest._id
  scrollThreadToBottom()

  const unreadItems = conv.items.filter((m) => m.status === 'new')
  for (const item of unreadItems) {
    try {
      const { data } = await api.patch(`/contact/${item._id}`, { status: 'read' })
      const idx = messages.value.findIndex((m) => m._id === item._id)
      if (idx !== -1) messages.value[idx] = data
    } catch (_) {}
  }
}

const sendReply = async () => {
  const text = replyText.value.trim()
  const target = activeReplyTarget.value
  if (!target || !text || sendingReply.value) return

  sendingReply.value = true
  try {
    const { data } = await api.post(`/contact/${target._id}/reply`, { text })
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

const removeConversation = async (conv) => {
  const count = conv.items.length
  const ok = await ui.confirm(
    'Delete Conversation',
    `Delete ${count > 1 ? `all ${count} messages` : 'this message'} from ${conv.name}? This cannot be undone.`
  )
  if (!ok) return

  try {
    await Promise.all(conv.items.map((m) => api.delete(`/contact/${m._id}`)))
    const deletedIds = new Set(conv.items.map((m) => m._id))
    messages.value = messages.value.filter((m) => !deletedIds.has(m._id))
    if (selectedKey.value === conv.key) {
      selectedKey.value = conversations.value[0]?.key || null
    }
    ui.toast('Conversation deleted', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to delete conversation', 'error')
  }
}

const hasAvatar = (conv) => {
  const img = conv?.user?.image
  return Boolean(
    img &&
    !img.includes('via.placeholder.com') &&
    !avatarFailed.value[conv.key]
  )
}

const initials = (name) => {
  const n = (name || 'C').trim()
  const parts = n.split(/\s+/)
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
  return n.slice(0, 2).toUpperCase()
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
              ? 'bg-indigo-600 text-white border-indigo-600 shadow-sm shadow-indigo-600/20'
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
            class="w-full pl-9 pr-3 py-2 text-xs sm:text-sm bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-blue-600/15 focus:border-blue-500"
          />
        </div>
        <button
          @click="fetchMessages()"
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
      <!-- Left Pane: Conversations (1 per customer) -->
      <div class="lg:col-span-4 bg-white rounded-2xl border border-slate-200/80 shadow-sm overflow-hidden flex flex-col">
        <div class="px-4 py-3 border-b border-slate-100 flex items-center justify-between bg-slate-50/60">
          <span class="text-xs font-bold uppercase tracking-wider text-slate-500">
            Conversations ({{ filteredConversations.length }})
          </span>
        </div>

        <div v-if="loading" class="flex-1 flex flex-col items-center justify-center text-slate-400 gap-2 p-8">
          <Loader2 class="w-6 h-6 animate-spin" />
          <span class="text-xs font-medium">Loading inbox...</span>
        </div>

        <div v-else-if="filteredConversations.length === 0" class="flex-1 flex flex-col items-center justify-center text-slate-400 p-8 text-center">
          <MessageSquare class="w-9 h-9 mb-2 opacity-35" />
          <p class="text-sm font-semibold text-slate-600">No messages</p>
          <p class="text-xs mt-1">Customer messages from mobile & web will appear here.</p>
        </div>

        <div v-else class="flex-1 overflow-y-auto divide-y divide-slate-100">
          <button
            v-for="conv in filteredConversations"
            :key="conv.key"
            @click="selectConversation(conv)"
            :class="[
              'w-full text-left p-3.5 transition flex items-start gap-3 hover:bg-slate-50/90',
              selectedConversation?.key === conv.key
                ? 'bg-blue-50/40 border-l-2 border-l-blue-600'
                : 'border-l-2 border-l-transparent'
            ]"
          >
            <!-- Avatar -->
            <div class="relative flex-shrink-0">
              <div
                :class="[
                  'w-10 h-10 rounded-full flex items-center justify-center text-xs font-extrabold overflow-hidden',
                  conv.user
                    ? 'bg-slate-900 text-white'
                    : 'bg-slate-100 text-slate-600 border border-slate-200'
                ]"
              >
                <img
                  v-if="hasAvatar(conv)"
                  :src="conv.user.image"
                  :alt="conv.name"
                  referrerpolicy="no-referrer"
                  class="w-full h-full object-cover"
                  @error="avatarFailed[conv.key] = true"
                />
                <span v-else>{{ initials(conv.name) }}</span>
              </div>
              <span
                :class="[
                  'absolute -bottom-0.5 -right-0.5 w-3 h-3 rounded-full border-2 border-white',
                  statusDotClass(conv.status)
                ]"
              ></span>
            </div>

            <!-- Summary -->
            <div class="min-w-0 flex-1">
              <div class="flex items-center justify-between gap-2">
                <div class="flex items-center gap-1.5 min-w-0">
                  <p class="text-sm font-bold text-slate-900 truncate">{{ conv.name }}</p>
                  <span
                    v-if="conv.unreadCount > 0"
                    class="px-1.5 py-0.5 rounded-full bg-indigo-600 text-white text-[10px] font-extrabold leading-none"
                  >
                    {{ conv.unreadCount }}
                  </span>
                </div>
                <span class="text-[10px] text-slate-400 flex-shrink-0">{{ formatTime(conv.latestAt) }}</span>
              </div>

              <div class="flex items-center gap-1.5 mt-1 flex-wrap">
                <span
                  :class="[
                    'inline-flex items-center gap-1 px-1.5 py-0.5 rounded text-[10px] font-bold',
                    conv.user
                      ? 'bg-indigo-50 text-indigo-700'
                      : 'bg-slate-100 text-slate-500'
                  ]"
                >
                  <UserCheck v-if="conv.user" class="w-2.5 h-2.5" />
                  <User v-else class="w-2.5 h-2.5" />
                  {{ conv.user ? 'Account' : 'Guest' }}
                </span>
                <span class="px-1.5 py-0.5 rounded bg-slate-100 text-slate-600 text-[10px] font-semibold truncate max-w-[130px]">
                  {{ conv.latest.topic }}
                </span>
                <span
                  v-if="conv.topics.length > 1"
                  class="px-1.5 py-0.5 rounded bg-slate-100 text-slate-500 text-[10px] font-bold"
                >
                  +{{ conv.topics.length - 1 }}
                </span>
              </div>

              <p class="text-xs text-slate-500 truncate mt-1.5">
                {{ conv.latest.message }}
              </p>
            </div>
          </button>
        </div>
      </div>

      <!-- Right Pane: Combined Thread (separated by topic) + Reply -->
      <div class="lg:col-span-8 bg-white rounded-2xl border border-slate-200/80 shadow-sm flex flex-col overflow-hidden">
        <div v-if="!selectedConversation" class="flex-1 flex flex-col items-center justify-center text-slate-400 p-10">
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
                  selectedConversation.user
                    ? 'bg-slate-900 text-white'
                    : 'bg-slate-100 text-slate-600 border border-slate-200'
                ]"
              >
                <img
                  v-if="hasAvatar(selectedConversation)"
                  :src="selectedConversation.user.image"
                  :alt="selectedConversation.name"
                  class="w-full h-full object-cover"
                  @error="avatarFailed[selectedConversation.key] = true"
                />
                <span v-else>{{ initials(selectedConversation.name) }}</span>
              </div>
              <div class="min-w-0">
                <div class="flex items-center gap-2 flex-wrap">
                  <h2 class="text-base font-extrabold text-slate-900 truncate">
                    {{ selectedConversation.name }}
                  </h2>
                  <span
                    :class="[
                      'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-bold',
                      selectedConversation.user
                        ? 'bg-indigo-50 text-indigo-700 border border-indigo-200'
                        : 'bg-slate-100 text-slate-600 border border-slate-200'
                    ]"
                  >
                    <UserCheck v-if="selectedConversation.user" class="w-3 h-3" />
                    <User v-else class="w-3 h-3" />
                    {{ selectedConversation.user ? 'Registered Account' : 'Guest' }}
                  </span>
                  <span
                    :class="[
                      'px-2 py-0.5 rounded-full text-[10px] font-bold uppercase border',
                      statusPillClass(selectedConversation.status)
                    ]"
                  >
                    {{ selectedConversation.status }}
                  </span>
                </div>

                <div class="flex flex-wrap items-center gap-3 mt-1 text-xs text-slate-500">
                  <a
                    :href="`mailto:${selectedConversation.email}`"
                    class="inline-flex items-center gap-1 hover:text-slate-900 font-medium"
                  >
                    <Mail class="w-3.5 h-3.5" />
                    {{ selectedConversation.email }}
                  </a>
                  <span v-if="selectedConversation.phone" class="inline-flex items-center gap-1">
                    <Phone class="w-3.5 h-3.5" />
                    {{ selectedConversation.phone }}
                  </span>
                  <span class="inline-flex items-center gap-1">
                    <Smartphone v-if="selectedConversation.source === 'mobile'" class="w-3.5 h-3.5" />
                    <Globe v-else class="w-3.5 h-3.5" />
                    {{ selectedConversation.source === 'web' ? 'Website' : 'Mobile App' }}
                  </span>
                </div>
              </div>
            </div>

            <div class="flex items-center gap-2">
              <a
                :href="`mailto:${selectedConversation.email}?subject=Re: ${encodeURIComponent(activeReplyTarget?.topic || selectedConversation.latest.topic)}`"
                class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold text-slate-700 bg-white border border-slate-200 hover:bg-slate-50 transition"
                title="Open in Email App"
              >
                <ExternalLink class="w-3.5 h-3.5" />
                Email
              </a>
              <button
                @click="removeConversation(selectedConversation)"
                class="p-2 rounded-xl text-rose-600 bg-rose-50 hover:bg-rose-100 transition"
                title="Delete conversation"
              >
                <Trash2 class="w-4 h-4" />
              </button>
            </div>
          </div>

          <!-- Combined Chat Thread (Separated by Topic) -->
          <div class="flex-1 overflow-y-auto p-5 space-y-5 bg-slate-50/30">
            <template v-for="item in selectedConversation.items" :key="item._id">
              <!-- Topic Separator -->
              <div class="flex items-center gap-3">
                <div class="flex-1 h-px bg-slate-200/80"></div>
                <span class="px-3 py-1 rounded-full bg-white text-slate-600 text-[11px] font-bold border border-slate-200 shadow-2xs">
                  Topic: {{ item.topic }} · {{ formatTime(item.createdAt) }}
                </span>
                <div class="flex-1 h-px bg-slate-200/80"></div>
              </div>

              <!-- Customer Message Bubble -->
              <div class="flex items-end gap-2.5 max-w-[85%]">
                <div class="w-7 h-7 rounded-full bg-slate-200 text-slate-700 flex items-center justify-center text-[10px] font-extrabold flex-shrink-0 overflow-hidden">
                  <img
                    v-if="hasAvatar(selectedConversation)"
                    :src="selectedConversation.user.image"
                    :alt="selectedConversation.name"
                    class="w-full h-full object-cover"
                    @error="avatarFailed[selectedConversation.key] = true"
                  />
                  <span v-else>{{ initials(selectedConversation.name) }}</span>
                </div>
                <div class="bg-white border border-slate-200/90 rounded-2xl rounded-bl-md px-4 py-3 shadow-sm">
                  <div class="flex flex-wrap items-center gap-x-2 gap-y-0.5 mb-1.5">
                    <span class="text-[11px] font-bold text-slate-700">{{ item.name }}</span>
                    <span
                      v-if="item.email"
                      class="inline-flex items-center gap-1 text-[10px] text-slate-400"
                    >
                      <Mail class="w-2.5 h-2.5" />
                      {{ item.email }}
                    </span>
                    <span
                      v-if="item.phone"
                      class="inline-flex items-center gap-1 text-[10px] text-slate-400"
                    >
                      <Phone class="w-2.5 h-2.5" />
                      {{ item.phone }}
                    </span>
                  </div>
                  <p class="text-sm text-slate-800 leading-relaxed whitespace-pre-wrap">{{ item.message }}</p>
                </div>
              </div>

              <!-- Replies for this Topic (Customer on Left, Admin on Right) -->
              <div
                v-for="reply in item.replies || []"
                :key="reply._id"
                :class="reply.senderRole === 'customer' ? 'items-start' : 'items-end'"
                class="flex flex-col"
              >
                <div
                  v-if="reply.senderRole === 'customer'"
                  class="flex items-end gap-2.5 max-w-[85%]"
                >
                  <div class="w-7 h-7 rounded-full bg-slate-200 text-slate-700 flex items-center justify-center text-[10px] font-extrabold flex-shrink-0 overflow-hidden">
                    <img
                      v-if="hasAvatar(selectedConversation)"
                      :src="selectedConversation.user.image"
                      :alt="selectedConversation.name"
                      class="w-full h-full object-cover"
                      @error="avatarFailed[selectedConversation.key] = true"
                    />
                    <span v-else>{{ initials(selectedConversation.name) }}</span>
                  </div>
                  <div class="bg-white border border-slate-200/80 text-slate-800 rounded-2xl rounded-bl-md px-4 py-3 shadow-xs">
                    <p class="text-[11px] font-bold text-slate-900 mb-1">
                      {{ reply.senderName || item.name }}
                    </p>
                    <p class="text-sm leading-relaxed whitespace-pre-wrap">{{ reply.text }}</p>
                  </div>
                </div>
                <div
                  v-else
                  class="max-w-[85%] bg-indigo-600 text-white rounded-2xl rounded-br-md px-4 py-3 shadow-sm shadow-indigo-600/20"
                >
                  <p class="text-[10px] font-bold text-indigo-100 mb-1">
                    {{ reply.senderName || 'Support' }}
                  </p>
                  <p class="text-sm leading-relaxed whitespace-pre-wrap">{{ reply.text }}</p>
                </div>
                <span class="text-[10px] text-slate-400 mt-1 px-1 flex items-center gap-1">
                  <Clock class="w-2.5 h-2.5" />
                  {{ formatTime(reply.createdAt) }}
                </span>
              </div>
            </template>

            <div ref="threadEndRef"></div>
          </div>

          <!-- Reply Composer -->
          <div class="p-4 border-t border-slate-100 bg-white space-y-2.5">
            <!-- Topic selector when customer sent multiple topics -->
            <div
              v-if="selectedConversation.items.length > 1"
              class="flex items-center gap-1.5 flex-wrap"
            >
              <span class="text-[11px] font-semibold text-slate-400 mr-1">Replying to:</span>
              <button
                v-for="item in selectedConversation.items"
                :key="item._id"
                @click="replyTargetId = item._id"
                :class="[
                  'px-2.5 py-1 rounded-lg text-[11px] font-bold border transition',
                  activeReplyTarget?._id === item._id
                    ? 'bg-indigo-600 text-white border-indigo-600 shadow-xs'
                    : 'bg-slate-50 text-slate-600 border-slate-200 hover:bg-slate-100'
                ]"
              >
                {{ item.topic }}
              </button>
            </div>

            <div class="flex items-end gap-2.5">
              <textarea
                v-model="replyText"
                @keydown="handleReplyKeydown"
                rows="2"
                :placeholder="selectedConversation.user
                  ? `Reply to ${selectedConversation.name} on ${activeReplyTarget?.topic || 'message'}...`
                  : `Write a reply to ${selectedConversation.name} (guest)...`"
                class="flex-1 px-3.5 py-2.5 text-sm bg-slate-50 border border-slate-200 rounded-xl resize-none focus:outline-none focus:ring-2 focus:ring-blue-600/15 focus:border-blue-500"
              ></textarea>
              <button
                @click="sendReply"
                :disabled="sendingReply || !replyText.trim()"
                class="inline-flex items-center gap-1.5 px-4 py-3 rounded-xl bg-indigo-600 text-white text-xs font-bold hover:bg-indigo-700 shadow-sm shadow-indigo-600/25 transition disabled:opacity-50 disabled:cursor-not-allowed flex-shrink-0 cursor-pointer"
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
