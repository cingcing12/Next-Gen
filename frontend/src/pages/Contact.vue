<script setup>
import { ref, onMounted } from 'vue'
import {
  Mail,
  Phone,
  MapPin,
  Send,
  MessageSquare,
  Clock,
  ChevronDown,
  ChevronUp,
  ArrowUpRight
} from 'lucide-vue-next'
import { useAuthStore } from '../stores/auth'
import { useUIStore } from '../stores/ui'
import api from '../api/axios'

const authStore = useAuthStore()
const ui = useUIStore()

const fullName = ref('')
const email = ref('')
const phone = ref('')
const subject = ref('Order Status')
const message = ref('')
const isSubmitting = ref(false)

onMounted(() => {
  const u = authStore.user
  if (u) {
    if (!fullName.value && u.fullName) fullName.value = u.fullName
    if (!email.value && u.email) email.value = u.email
    const contact = u.phone || u.telegramUsername || ''
    if (!phone.value && contact) phone.value = contact
  }
})

const subjects = [
  'Order Status',
  'Bakong KHQR Payment',
  'Size & Fitting',
  'Returns & Exchange',
  'General Inquiry'
]

const faqs = ref([
  {
    q: 'How fast is delivery across Cambodia?',
    a: 'Phnom Penh orders arrive within 2–4 hours or same-day. Provincial orders via Vireak Buntham Express or J&T Express arrive within 24–48 hours with tracking.',
    open: true
  },
  {
    q: 'How does Bakong KHQR payment work?',
    a: 'At checkout, a dynamic KHQR code is generated for your exact order total. Scan it with any Cambodian banking app (ABA, ACLEDA, Wing, Canadia, etc.) for instant verification.',
    open: false
  },
  {
    q: 'What is your size exchange and return policy?',
    a: 'We offer a 30-day exchange policy. Keep original tags attached and contact us with your Order ID to arrange a courier exchange.',
    open: false
  },
  {
    q: 'Can I inspect items before paying Cash on Delivery?',
    a: 'Yes. For Cash on Delivery (COD) orders in Phnom Penh, you may check the package with our rider before completing payment.',
    open: false
  }
])

const toggleFaq = (idx) => {
  faqs.value[idx].open = !faqs.value[idx].open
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
          Customer Support
        </p>
        <h1 class="text-2xl sm:text-4xl font-bold text-slate-900 tracking-tight">
          Contact Us
        </h1>
        <p class="text-sm sm:text-base text-slate-500 mt-2 max-w-xl">
          Questions about sizing, delivery, or Bakong KHQR checkout? Reach our Phnom Penh team directly or send a message below.
        </p>
      </div>
    </div>

    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-8 sm:pt-10 space-y-8">

      <!-- Direct Contact Channels -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <a
          href="https://t.me"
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
              <p class="text-sm font-medium text-slate-700 mt-0.5">@nextgen_support</p>
              <p class="text-xs text-slate-400 mt-1">Replies under 5 mins</p>
            </div>
          </div>
          <ArrowUpRight class="w-4 h-4 text-slate-300 group-hover:text-slate-700 transition-colors" />
        </a>

        <a
          href="tel:+85512345678"
          class="bg-white p-5 rounded-xl border border-slate-200/90 hover:border-slate-400 transition-colors group flex items-start justify-between"
        >
          <div class="flex items-start gap-3.5">
            <div class="w-10 h-10 rounded-lg bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
              <Phone class="w-5 h-5" />
            </div>
            <div>
              <h2 class="text-sm font-semibold text-slate-900">Phone</h2>
              <p class="text-sm font-medium text-slate-700 mt-0.5">+855 12 345 678</p>
              <p class="text-xs text-slate-400 mt-1">Daily, 8:00 AM – 9:00 PM</p>
            </div>
          </div>
          <ArrowUpRight class="w-4 h-4 text-slate-300 group-hover:text-slate-700 transition-colors" />
        </a>

        <a
          href="mailto:support@nextgen.com"
          class="bg-white p-5 rounded-xl border border-slate-200/90 hover:border-slate-400 transition-colors group flex items-start justify-between"
        >
          <div class="flex items-start gap-3.5">
            <div class="w-10 h-10 rounded-lg bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
              <Mail class="w-5 h-5" />
            </div>
            <div>
              <h2 class="text-sm font-semibold text-slate-900">Email</h2>
              <p class="text-sm font-medium text-slate-700 mt-0.5">support@nextgen.com</p>
              <p class="text-xs text-slate-400 mt-1">Orders & wholesale</p>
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
                <h2 class="text-sm font-semibold text-slate-900">Showroom & Pickup</h2>
                <p class="text-xs text-slate-600 leading-relaxed mt-1">
                  Street 302, Boeung Keng Kang 1 (BKK1), Khan Chamkarmon, Phnom Penh 120102
                </p>
              </div>
            </div>

            <div class="flex items-center justify-between pt-3 border-t border-slate-100 text-xs">
              <div class="flex items-center gap-2 text-slate-600">
                <Clock class="w-4 h-4 text-slate-400" />
                <span>Open daily, 8:00 AM – 9:00 PM</span>
              </div>
              <span class="text-emerald-700 bg-emerald-50 border border-emerald-200 px-2 py-0.5 rounded-md font-medium">
                Open
              </span>
            </div>

            <div class="pt-3 border-t border-slate-100">
              <p class="text-xs font-medium text-slate-500 mb-2">Delivery partners</p>
              <div class="flex flex-wrap gap-1.5">
                <span class="px-2.5 py-1 bg-slate-100 text-slate-700 rounded-md text-xs font-medium">
                  Vireak Buntham
                </span>
                <span class="px-2.5 py-1 bg-slate-100 text-slate-700 rounded-md text-xs font-medium">
                  J&T Express
                </span>
                <span class="px-2.5 py-1 bg-slate-100 text-slate-700 rounded-md text-xs font-medium">
                  GrabExpress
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
                v-for="(faq, idx) in faqs"
                :key="idx"
                class="py-3 first:pt-0 last:pb-0"
              >
                <button
                  type="button"
                  @click="toggleFaq(idx)"
                  class="w-full text-left flex items-center justify-between gap-3 text-xs sm:text-sm font-medium text-slate-800 hover:text-slate-950 transition-colors cursor-pointer py-1"
                >
                  <span>{{ faq.q }}</span>
                  <ChevronUp v-if="faq.open" class="w-4 h-4 text-slate-500 shrink-0" />
                  <ChevronDown v-else class="w-4 h-4 text-slate-400 shrink-0" />
                </button>
                <p v-if="faq.open" class="text-xs text-slate-500 leading-relaxed mt-1.5 pr-6">
                  {{ faq.a }}
                </p>
              </div>
            </div>
          </div>

        </div>

        <!-- Right Column: Message Form -->
        <div class="lg:col-span-7 bg-white p-6 sm:p-8 rounded-2xl border border-slate-200/90">
          <div class="mb-6">
            <h2 class="text-lg sm:text-xl font-bold text-slate-900 tracking-tight">
              Send a message
            </h2>
            <p class="text-xs sm:text-sm text-slate-500 mt-1">
              Fill out the form below and our team will get back to you shortly.
            </p>
          </div>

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
        </div>

      </div>
    </div>

  </div>
</template>
