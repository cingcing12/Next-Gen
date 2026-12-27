<script setup>
import { ref, computed, nextTick, onMounted, onUnmounted } from 'vue'
import {
  Mail,
  Phone,
  MapPin,
  Send,
  MessageSquare,
  Clock,
  ChevronDown,
  ChevronUp,
  ArrowUpRight,
  Lock,
  Plus,
  LogIn
} from 'lucide-vue-next'
import { useAuthStore } from '../stores/auth'
import { useSystemStore } from '../stores/system'
import { useUIStore } from '../stores/ui'
import api from '../api/axios'

const authStore = useAuthStore()
const systemStore = useSystemStore()
const ui = useUIStore()

const contactInfo = computed(() => {
  const cp = systemStore.config?.contactPage || {}
  return {
    eyebrow: cp.eyebrow || 'Customer Support',
    heroTitle: cp.heroTitle || 'Contact Us',
    heroDescription: cp.heroDescription || 'Questions about sizing, delivery, or Bakong KHQR checkout? Reach our Phnom Penh team directly or send a message below.',
    telegramHandle: cp.telegramHandle || '@nextgen_support',
    telegramNote: cp.telegramNote || 'Replies under 5 mins',
    phone: cp.phone || '+855 12 345 678',
    phoneNote: cp.phoneNote || 'Daily, 8:00 AM – 9:00 PM',
    email: cp.email || 'support@nextgen.com',
    emailNote: cp.emailNote || 'Orders & wholesale',
    showroomTitle: cp.showroomTitle || 'Showroom & Pickup',
    showroomAddress: cp.showroomAddress || 'Street 302, Boeung Keng Kang 1 (BKK1), Khan Chamkarmon, Phnom Penh 120102',
    openHours: cp.openHours || 'Open daily, 8:00 AM – 9:00 PM',
    isOpen: cp.isOpen !== undefined ? cp.isOpen : true,
    deliveryPartners: Array.isArray(cp.deliveryPartners) && cp.deliveryPartners.length
      ? cp.deliveryPartners
      : ['Vireak Buntham', 'J&T Express', 'GrabExpress'],
    faqs: Array.isArray(cp.faqs) && cp.faqs.length
      ? cp.faqs
      : defaultFaqs,
  }
})

const activeMode = ref('form') // 'form' | 'chat'

const fullName = ref('')
const email = ref('')
const phone = ref('')
const subject = ref('Order Status')
const message = ref('')
const isSubmitting = ref(false)

// Live Chat state (requires authenticated user)
const chatThreads = ref([])
const activeThreadId = ref(null)
const isNewThread = ref(false)
const chatTopic = ref('General Inquiry')
const chatInput = ref('')
const loadingChats = ref(false)
const sendingChat = ref(false)
const chatScrollRef = ref(null)
let chatEventSource = null

const activeThread = computed(() => {
  if (isNewThread.value || !activeThreadId.value) return null
  return chatThreads.value.find((t) => t._id === activeThreadId.value) || null
})

const scrollToBottom = async () => {
  await nextTick()
  if (chatScrollRef.value) {
    chatScrollRef.value.scrollTop = chatScrollRef.value.scrollHeight
  }
}

const formatChatTime = (iso) => {
  if (!iso) return ''
  return new Date(iso).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
}

const fetchMyChats = async ({ silent = false } = {}) => {
  if (!authStore.isAuthenticated) return
  if (!silent) loadingChats.value = true
  try {
    const { data } = await api.get('/contact/my')
    chatThreads.value = data.messages || []
    if (!isNewThread.value && chatThreads.value.length > 0 && !activeThreadId.value) {
      activeThreadId.value = chatThreads.value[0]._id
    }
    await scrollToBottom()
  } catch (err) {
    if (!silent) {
      ui.toast(err.response?.data?.message || 'Failed to load live chat.', 'error')
    }
  } finally {
    if (!silent) loadingChats.value = false
  }
}

const connectChatStream = () => {
  if (chatEventSource || !authStore.isAuthenticated) return
  const token = authStore.token || localStorage.getItem('userToken')
  if (!token) return
  const baseUrl = (api.defaults.baseURL || '/api').replace(/\/$/, '')
  chatEventSource = new EventSource(`${baseUrl}/contact/my/stream?token=${encodeURIComponent(token)}`)

  chatEventSource.addEventListener('connected', () => {
    fetchMyChats({ silent: true })
  })

  chatEventSource.addEventListener('contact_created', (e) => {
    try {
      const doc = JSON.parse(e.data)
      if (!chatThreads.value.some((t) => t._id === doc._id)) {
        chatThreads.value.unshift(doc)
      }
      if (!activeThreadId.value) {
        activeThreadId.value = doc._id
        isNewThread.value = false
      }
      scrollToBottom()
    } catch (_) {}
  })

  chatEventSource.addEventListener('contact_updated', (e) => {
    try {
      const doc = JSON.parse(e.data)
      const idx = chatThreads.value.findIndex((t) => t._id === doc._id)
      if (idx !== -1) {
        chatThreads.value[idx] = doc
      } else {
        chatThreads.value.unshift(doc)
      }
      scrollToBottom()
    } catch (_) {}
  })
}

const openLiveChat = async () => {
  activeMode.value = 'chat'
  if (authStore.isAuthenticated) {
    await fetchMyChats()
    connectChatStream()
  }
}

const startNewChat = () => {
  isNewThread.value = true
  activeThreadId.value = null
}

const selectThread = (id) => {
  isNewThread.value = false
  activeThreadId.value = id
  scrollToBottom()
}

const sendLiveChatMessage = async () => {
  const text = chatInput.value.trim()
  if (!text || sendingChat.value || !authStore.isAuthenticated) return

  sendingChat.value = true
  try {
    if (activeThread.value) {
      const { data } = await api.post(`/contact/${activeThread.value._id}/customer-reply`, { text })
      const idx = chatThreads.value.findIndex((t) => t._id === data._id)
      if (idx !== -1) chatThreads.value[idx] = data
    } else {
      const u = authStore.user || {}
      const { data } = await api.post('/contact', {
        topic: chatTopic.value,
        name: u.fullName || 'Customer',
        phone: u.phone || u.telegramUsername || '',
        email: u.email || '',
        message: text,
        source: 'web'
      })
      const created = data.data
      if (created) {
        if (!chatThreads.value.some((t) => t._id === created._id)) {
          chatThreads.value.unshift(created)
        }
        isNewThread.value = false
        activeThreadId.value = created._id
      }
    }
    chatInput.value = ''
    await scrollToBottom()
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to send message.', 'error')
  } finally {
    sendingChat.value = false
  }
}

onMounted(() => {
  if (!systemStore.config) {
    systemStore.fetchConfig()
  }
  systemStore.initSSE()
  const u = authStore.user
  if (u) {
    if (!fullName.value && u.fullName) fullName.value = u.fullName
    if (!email.value && u.email) email.value = u.email
    const contact = u.phone || u.telegramUsername || ''
    if (!phone.value && contact) phone.value = contact
  }
})

onUnmounted(() => {
  if (chatEventSource) {
    chatEventSource.close()
    chatEventSource = null
  }
})

const subjects = [
  'Order Status',
  'Bakong KHQR Payment',
  'Size & Fitting',
  'Returns & Exchange',
  'General Inquiry'
]

const defaultFaqs = [
  {
    q: 'How fast is delivery across Cambodia?',
    a: 'Phnom Penh orders arrive within 2–4 hours or same-day. Provincial orders via Vireak Buntham Express or J&T Express arrive within 24–48 hours with tracking.',
  },
  {
    q: 'How does Bakong KHQR payment work?',
    a: 'At checkout, a dynamic KHQR code is generated for your exact order total. Scan it with any Cambodian banking app (ABA, ACLEDA, Wing, Canadia, etc.) for instant verification.',
  },
  {
    q: 'What is your size exchange and return policy?',
    a: 'We offer a 30-day exchange policy. Keep original tags attached and contact us with your Order ID to arrange a courier exchange.',
  },
  {
    q: 'Can I inspect items before paying Cash on Delivery?',
    a: 'Yes. For Cash on Delivery (COD) orders in Phnom Penh, you may check the package with our rider before completing payment.',
  }
]

const openFaqIndex = ref(0)

const toggleFaq = (idx) => {
  openFaqIndex.value = openFaqIndex.value === idx ? -1 : idx
}

const handleSubmit = async () => {
  if (!fullName.value.trim() || !email.value.trim() || !message.value.trim()) {
    ui.toast('Please fill out your name, email, and message.', 'error')
    return
  }

  isSubmitting.value = true
  try {
    await api.post('/contact', {
      topic: subject.value,
      name: fullName.value.trim(),
      phone: phone.value.trim(),
      email: email.value.trim(),
      message: message.value.trim(),
      source: 'web'
    })
    ui.toast('Message sent successfully! Our team will respond within 1 hour.', 'success')
    fullName.value = ''
    email.value = ''
    phone.value = ''
    message.value = ''
    subject.value = 'Order Status'
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to send message.', 'error')
  } finally {
    isSubmitting.value = false
  }
}
</script>

<template>
  <div class="bg-slate-50 min-h-screen pb-16">

    <!-- Clean Page Header -->
    <div class="bg-white border-b border-slate-200/80">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10 sm:py-12">
        <p class="text-xs font-semibold uppercase tracking-widest text-slate-400 mb-2">
          {{ contactInfo.eyebrow }}
        </p>
        <h1 class="text-2xl sm:text-4xl font-bold text-slate-900 tracking-tight">
          {{ contactInfo.heroTitle }}
        </h1>
        <p class="text-sm sm:text-base text-slate-500 mt-2 max-w-xl">
          {{ contactInfo.heroDescription }}
        </p>
      </div>
    </div>

    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-8 sm:pt-10 space-y-8">

      <!-- Direct Contact Channels -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <a
          :href="`https://t.me/${contactInfo.telegramHandle.replace(/^@/, '')}`"
          target="_blank"
          rel="noopener noreferrer"
          class="bg-white p-5 rounded-xl border border-slate-200/90 hover:border-slate-400 transition-colors group flex items-start justify-between"
        >
          <div class="flex items-start gap-3.5">
            <div class="w-10 h-10 rounded-lg bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
              <MessageSquare class="w-5 h-5" />
            </div>
            <div>
              <h2 class="text-sm font-semibold text-slate-900">Telegram</h2>
              <p class="text-sm font-medium text-slate-700 mt-0.5">{{ contactInfo.telegramHandle }}</p>
              <p class="text-xs text-slate-400 mt-1">{{ contactInfo.telegramNote }}</p>
            </div>
          </div>
          <ArrowUpRight class="w-4 h-4 text-slate-300 group-hover:text-slate-700 transition-colors" />
        </a>

        <a
          :href="`tel:${contactInfo.phone.replace(/\s+/g, '')}`"
          class="bg-white p-5 rounded-xl border border-slate-200/90 hover:border-slate-400 transition-colors group flex items-start justify-between"
        >
          <div class="flex items-start gap-3.5">
            <div class="w-10 h-10 rounded-lg bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
              <Phone class="w-5 h-5" />
            </div>
            <div>
              <h2 class="text-sm font-semibold text-slate-900">Phone</h2>
              <p class="text-sm font-medium text-slate-700 mt-0.5">{{ contactInfo.phone }}</p>
              <p class="text-xs text-slate-400 mt-1">{{ contactInfo.phoneNote }}</p>
            </div>
          </div>
          <ArrowUpRight class="w-4 h-4 text-slate-300 group-hover:text-slate-700 transition-colors" />
        </a>

        <a
          :href="`mailto:${contactInfo.email}`"
          class="bg-white p-5 rounded-xl border border-slate-200/90 hover:border-slate-400 transition-colors group flex items-start justify-between"
        >
          <div class="flex items-start gap-3.5">
            <div class="w-10 h-10 rounded-lg bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
              <Mail class="w-5 h-5" />
            </div>
            <div>
              <h2 class="text-sm font-semibold text-slate-900">Email</h2>
              <p class="text-sm font-medium text-slate-700 mt-0.5">{{ contactInfo.email }}</p>
              <p class="text-xs text-slate-400 mt-1">{{ contactInfo.emailNote }}</p>
            </div>
          </div>
          <ArrowUpRight class="w-4 h-4 text-slate-300 group-hover:text-slate-700 transition-colors" />
        </a>
      </div>

      <!-- Main Grid: Store Details & FAQ (Left) + Form (Right) -->
      <div class="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">

        <!-- Left Column -->
        <div class="lg:col-span-5 space-y-6">

          <!-- Store Location & Delivery Info -->
          <div class="bg-white p-6 rounded-2xl border border-slate-200/90 space-y-4">
            <div class="flex items-start gap-3">
              <MapPin class="w-5 h-5 text-slate-700 shrink-0 mt-0.5" />
              <div>
                <h2 class="text-sm font-semibold text-slate-900">{{ contactInfo.showroomTitle }}</h2>
                <p class="text-xs text-slate-600 leading-relaxed mt-1">
                  {{ contactInfo.showroomAddress }}
                </p>
              </div>
            </div>

            <div class="flex items-center justify-between pt-3 border-t border-slate-100 text-xs">
              <div class="flex items-center gap-2 text-slate-600">
                <Clock class="w-4 h-4 text-slate-400" />
                <span>{{ contactInfo.openHours }}</span>
              </div>
              <span
                :class="contactInfo.isOpen
                  ? 'text-emerald-700 bg-emerald-50 border-emerald-200'
                  : 'text-rose-700 bg-rose-50 border-rose-200'"
                class="border px-2 py-0.5 rounded-md font-medium"
              >
                {{ contactInfo.isOpen ? 'Open' : 'Closed' }}
              </span>
            </div>

            <div class="pt-3 border-t border-slate-100">
              <p class="text-xs font-medium text-slate-500 mb-2">Delivery partners</p>
              <div class="flex flex-wrap gap-1.5">
                <span
                  v-for="partner in contactInfo.deliveryPartners"
                  :key="partner"
                  class="px-2.5 py-1 bg-slate-100 text-slate-700 rounded-md text-xs font-medium"
                >
                  {{ partner }}
                </span>
              </div>
            </div>
          </div>

          <!-- FAQ Accordion -->
          <div class="bg-white p-6 rounded-2xl border border-slate-200/90">
            <h2 class="text-sm font-semibold text-slate-900 mb-4">
              Frequently Asked Questions
            </h2>

            <div class="divide-y divide-slate-100">
              <div
                v-for="(faq, idx) in contactInfo.faqs"
                :key="idx"
                class="py-3 first:pt-0 last:pb-0"
              >
                <button
                  type="button"
                  @click="toggleFaq(idx)"
                  class="w-full text-left flex items-center justify-between gap-3 text-xs sm:text-sm font-medium text-slate-800 hover:text-slate-950 transition-colors cursor-pointer py-1"
                >
                  <span>{{ faq.q }}</span>
                  <ChevronUp v-if="openFaqIndex === idx" class="w-4 h-4 text-slate-500 shrink-0" />
                  <ChevronDown v-else class="w-4 h-4 text-slate-400 shrink-0" />
                </button>
                <p v-if="openFaqIndex === idx" class="text-xs text-slate-500 leading-relaxed mt-1.5 pr-6">
                  {{ faq.a }}
                </p>
              </div>
            </div>
          </div>

        </div>

        <!-- Right Column: Message Form & Live Chat -->
        <div class="lg:col-span-7 bg-white p-6 sm:p-8 rounded-2xl border border-slate-200/90 flex flex-col">
          <!-- Mode Switcher -->
          <div class="flex items-center justify-between gap-4 pb-5 mb-6 border-b border-slate-100 flex-wrap">
            <div>
              <h2 class="text-lg sm:text-xl font-bold text-slate-900 tracking-tight">
                {{ activeMode === 'chat' ? 'Live Support Chat' : 'Send a message' }}
              </h2>
              <p class="text-xs sm:text-sm text-slate-500 mt-0.5">
                {{
                  activeMode === 'chat'
                    ? 'Real-time support chat synced with your account.'
                    : 'Fill out the form below and our team will get back to you shortly.'
                }}
              </p>
            </div>

            <div class="inline-flex p-1 bg-slate-100 rounded-xl shrink-0">
              <button
                type="button"
                @click="activeMode = 'form'"
                :class="activeMode === 'form'
                  ? 'bg-white text-slate-900 shadow-xs'
                  : 'text-slate-600 hover:text-slate-900'"
                class="px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer"
              >
                Message Form
              </button>
              <button
                type="button"
                @click="openLiveChat"
                :class="activeMode === 'chat'
                  ? 'bg-indigo-600 text-white shadow-xs'
                  : 'text-slate-600 hover:text-slate-900'"
                class="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer"
              >
                <span class="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse"></span>
                <span>Live Chat</span>
              </button>
            </div>
          </div>

          <!-- LIVE CHAT TAB -->
          <template v-if="activeMode === 'chat'">
            <!-- Login Required Gate -->
            <div
              v-if="!authStore.isAuthenticated"
              class="flex-1 flex flex-col items-center justify-center text-center py-10 px-4 bg-slate-50/70 rounded-xl border border-slate-200/80"
            >
              <div class="w-12 h-12 rounded-2xl bg-indigo-50 text-indigo-600 flex items-center justify-center mb-4">
                <Lock class="w-5 h-5" />
              </div>
              <h3 class="text-base font-bold text-slate-900">Sign in required for Live Chat</h3>
              <p class="text-xs sm:text-sm text-slate-500 max-w-sm mt-1.5 leading-relaxed">
                Please sign in to your Next-Gen account to chat with our support team in real time and keep your conversation history.
              </p>
              <div class="flex flex-col sm:flex-row items-center gap-2.5 mt-6">
                <router-link
                  to="/login?redirect=/contact"
                  class="inline-flex items-center gap-2 px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-xs sm:text-sm font-semibold transition-colors"
                >
                  <LogIn class="w-4 h-4" />
                  <span>Sign In to Start Chat</span>
                </router-link>
                <button
                  type="button"
                  @click="activeMode = 'form'"
                  class="px-4 py-2.5 text-xs sm:text-sm font-medium text-slate-600 hover:text-slate-900 cursor-pointer"
                >
                  Use Message Form instead
                </button>
              </div>
            </div>

            <!-- Authenticated Live Chat Box -->
            <div v-else class="flex-1 flex flex-col min-h-[420px]">
              <!-- Thread Bar -->
              <div class="flex items-center justify-between gap-2 pb-3 mb-3 border-b border-slate-100 flex-wrap">
                <div class="flex items-center gap-2 overflow-x-auto max-w-full">
                  <button
                    v-for="t in chatThreads"
                    :key="t._id"
                    type="button"
                    @click="selectThread(t._id)"
                    :class="!isNewThread && activeThreadId === t._id
                      ? 'bg-indigo-600 text-white border-indigo-600'
                      : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'"
                    class="px-2.5 py-1 rounded-lg text-[11px] font-semibold border whitespace-nowrap transition-colors cursor-pointer"
                  >
                    {{ t.topic }}
                  </button>
                </div>
                <button
                  type="button"
                  @click="startNewChat"
                  class="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg text-[11px] font-semibold bg-slate-100 hover:bg-slate-200 text-slate-700 transition-colors cursor-pointer shrink-0"
                >
                  <Plus class="w-3.5 h-3.5" />
                  <span>New Chat</span>
                </button>
              </div>

              <!-- Topic Picker when starting a new chat -->
              <div v-if="!activeThread" class="mb-3">
                <p class="text-[11px] font-semibold text-slate-500 mb-1.5">Select a topic to start chatting:</p>
                <div class="flex flex-wrap gap-1.5">
                  <button
                    v-for="sub in subjects"
                    :key="sub"
                    type="button"
                    @click="chatTopic = sub"
                    :class="chatTopic === sub
                      ? 'bg-indigo-600 text-white border-indigo-600'
                      : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'"
                    class="px-2.5 py-1 rounded-lg text-[11px] font-medium border transition-colors cursor-pointer"
                  >
                    {{ sub }}
                  </button>
                </div>
              </div>

              <!-- Messages Feed -->
              <div
                ref="chatScrollRef"
                class="flex-1 overflow-y-auto space-y-3 p-4 bg-slate-50/80 rounded-xl border border-slate-200/70 max-h-[300px] min-h-[240px]"
              >
                <div v-if="loadingChats" class="h-full flex items-center justify-center text-xs text-slate-400">
                  Loading conversation...
                </div>

                <div v-else-if="!activeThread" class="h-full flex flex-col items-center justify-center text-center text-slate-400 py-8">
                  <MessageSquare class="w-7 h-7 mb-2 text-slate-300" />
                  <p class="text-xs font-medium text-slate-500">Type a message below to start a live chat with Next-Gen Support.</p>
                </div>

                <template v-else>
                  <!-- Initial Customer Message -->
                  <div class="flex justify-end">
                    <div class="max-w-[80%] bg-indigo-600 text-white rounded-2xl rounded-br-sm px-3.5 py-2.5 shadow-xs">
                      <p class="text-xs sm:text-sm leading-relaxed">{{ activeThread.message }}</p>
                      <p class="text-[10px] text-indigo-200 text-right mt-1">{{ formatChatTime(activeThread.createdAt) }}</p>
                    </div>
                  </div>

                  <!-- Replies -->
                  <div
                    v-for="rep in activeThread.replies"
                    :key="rep._id"
                    :class="rep.senderRole === 'customer' ? 'justify-end' : 'justify-start'"
                    class="flex"
                  >
                    <div
                      :class="rep.senderRole === 'customer'
                        ? 'bg-indigo-600 text-white rounded-2xl rounded-br-sm'
                        : 'bg-white text-slate-800 border border-slate-200 rounded-2xl rounded-bl-sm'"
                      class="max-w-[80%] px-3.5 py-2.5 shadow-xs"
                    >
                      <p
                        v-if="rep.senderRole !== 'customer'"
                        class="text-[10px] font-bold text-indigo-600 mb-0.5"
                      >
                        {{ rep.senderName || 'Next-Gen Support' }}
                      </p>
                      <p class="text-xs sm:text-sm leading-relaxed">{{ rep.text }}</p>
                      <p
                        :class="rep.senderRole === 'customer' ? 'text-indigo-200' : 'text-slate-400'"
                        class="text-[10px] text-right mt-1"
                      >
                        {{ formatChatTime(rep.createdAt) }}
                      </p>
                    </div>
                  </div>
                </template>
              </div>

              <!-- Chat Input -->
              <form class="flex items-center gap-2 mt-3" @submit.prevent="sendLiveChatMessage">
                <input
                  v-model="chatInput"
                  type="text"
                  placeholder="Write your message..."
                  class="flex-1 px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-indigo-600 focus:ring-2 focus:ring-indigo-600/10 transition-all"
                />
                <button
                  type="submit"
                  :disabled="sendingChat || !chatInput.trim()"
                  class="inline-flex items-center gap-1.5 px-4 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-xs sm:text-sm font-semibold transition-colors disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer shrink-0"
                >
                  <Send class="w-4 h-4" />
                  <span>{{ sendingChat ? 'Sending...' : 'Send' }}</span>
                </button>
              </form>
            </div>
          </template>

          <!-- MESSAGE FORM TAB -->
          <template v-else>
          <!-- Topic Selector -->
          <div class="mb-5">
            <label class="block text-xs font-semibold text-slate-700 mb-2">
              Topic
            </label>
            <div class="flex flex-wrap gap-2">
              <button
                v-for="sub in subjects"
                :key="sub"
                type="button"
                @click="subject = sub"
                :class="subject === sub
                  ? 'bg-indigo-600 text-white border-indigo-600'
                  : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400 hover:text-slate-900'"
                class="px-3 py-1.5 rounded-lg text-xs font-medium border transition-colors cursor-pointer"
              >
                {{ sub }}
              </button>
            </div>
          </div>

          <form class="space-y-4" @submit.prevent="handleSubmit">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label for="name" class="block text-xs font-semibold text-slate-700 mb-1.5">
                  Full name <span class="text-red-500">*</span>
                </label>
                <input
                  id="name"
                  v-model="fullName"
                  type="text"
                  required
                  placeholder="Your full name"
                  class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-slate-900 focus:ring-2 focus:ring-slate-900/10 transition-all"
                />
              </div>

              <div>
                <label for="phone" class="block text-xs font-semibold text-slate-700 mb-1.5">
                  Phone or Telegram
                </label>
                <input
                  id="phone"
                  v-model="phone"
                  type="text"
                  placeholder="+855 12 345 678"
                  class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-slate-900 focus:ring-2 focus:ring-slate-900/10 transition-all"
                />
              </div>
            </div>

            <div>
              <label for="email" class="block text-xs font-semibold text-slate-700 mb-1.5">
                Email <span class="text-red-500">*</span>
              </label>
              <input
                id="email"
                v-model="email"
                type="email"
                required
                placeholder="name@example.com"
                class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-slate-900 focus:ring-2 focus:ring-slate-900/10 transition-all"
              />
            </div>

            <div>
              <div class="flex items-center justify-between mb-1.5">
                <label for="message" class="block text-xs font-semibold text-slate-700">
                  Message <span class="text-red-500">*</span>
                </label>
                <span class="text-[11px] text-slate-400">{{ message.length }} chars</span>
              </div>
              <textarea
                id="message"
                v-model="message"
                rows="4"
                required
                placeholder="How can we help? Include your Order ID if asking about an order."
                class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-slate-900 focus:ring-2 focus:ring-slate-900/10 transition-all resize-none"
              ></textarea>
            </div>

            <button
              type="submit"
              :disabled="isSubmitting"
              class="w-full flex items-center justify-center gap-2 py-2.5 px-5 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-semibold transition-colors active:scale-[0.99] disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer"
            >
              <template v-if="isSubmitting">
                <div class="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin"></div>
                <span>Sending...</span>
              </template>
              <template v-else>
                <Send class="w-4 h-4" />
                <span>Send message</span>
              </template>
            </button>
          </form>
          </template>
        </div>

      </div>
    </div>

  </div>
</template>
