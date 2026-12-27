<script setup>
import { ref, computed, onMounted, onUnmounted, watch } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useUIStore } from '../stores/ui'
import { useSystemStore } from '../stores/system'
import {
  User,
  Mail,
  Phone,
  Send,
  MapPin,
  Shield,
  ShieldCheck,
  ShieldAlert,
  Camera,
  Save,
  ShoppingBag,
  Package,
  Clock,
  Truck,
  CheckCircle2,
  ChevronRight,
  ChevronLeft,
  Search,
  Printer,
  X,
  ExternalLink,
  Copy,
  Check,
  Loader2,
  Calendar,
  CreditCard,
  QrCode,
  Sparkles,
  ArrowRight,
  Filter,
  Eye,
  Key,
  Edit3,
  Star,
  MessageSquareWarning,
  Monitor,
  Smartphone,
  Tablet,
  LogOut,
  Info,
  RefreshCw
} from 'lucide-vue-next'
import api from '../api/axios'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()
const ui = useUIStore()
const systemStore = useSystemStore()

// Active Tab ('profile', 'orders', 'security', 'address')
const activeTab = ref('orders') // default to orders or profile if user has orders

// Profile state
const profile = ref({
  fullName: '',
  email: '',
  phone: '',
  address: '',
  telegram: '',
  avatar: '',
  role: 'user',
  createdAt: null,
})

const is2FAEnabled = ref(false)
const loadingProfile = ref(false)
const isSaving = ref(false)
const isUploading = ref(false)
const copiedOrderId = ref(null)

// Orders state
const orders = ref([])
const loadingOrders = ref(false)
const orderSearchQuery = ref('')
const orderStatusFilter = ref('all') // 'all', 'paid', 'unpaid', 'delivered', 'processing'
const orderYearFilter = ref('all')
const orderMonthFilter = ref('all')
const selectedOrder = ref(null)
const isReceiptModalOpen = ref(false)
const isTrackingModalOpen = ref(false)

// Fetch user profile
const fetchProfile = async () => {
  try {
    loadingProfile.value = true
    const response = await api.get('/users/profile')
    const data = response.data
    profile.value.fullName = data.fullName || ''
    profile.value.email = data.email || ''
    profile.value.phone = data.phone || ''
    profile.value.address = data.address || ''
    profile.value.telegram = data.telegramUsername || data.telegram || ''
    profile.value.avatar = data.image && !data.image.includes('via.placeholder') ? data.image : (authStore.user?.image || profile.value.avatar)
    profile.value.role = data.role || 'user'
    profile.value.createdAt = data.createdAt
    is2FAEnabled.value = !!data.twoFactorEnabled
  } catch (err) {
    ui.toast('Failed to load profile details', 'error')
  } finally {
    loadingProfile.value = false
  }
}

// Fetch user orders
const fetchOrders = async (silent = false) => {
  try {
    if (!silent) loadingOrders.value = true
    const res = await api.get('/orders/myorders')
    const latest = Array.isArray(res.data) ? res.data : []
    orders.value = latest
    if (selectedOrder.value) {
      const refreshed = latest.find(o => o._id === selectedOrder.value._id)
      if (refreshed) selectedOrder.value = refreshed
    }
    if (postDeliveryOrder.value) {
      const refreshed = latest.find(o => o._id === postDeliveryOrder.value._id)
      if (refreshed) postDeliveryOrder.value = refreshed
    }
    // If no orders yet, switch default tab to 'profile', otherwise keep 'orders'
    if (!silent) {
      if (orders.value.length === 0 && !route.query.tab) {
        activeTab.value = 'profile'
      } else if (route.query.tab) {
        activeTab.value = route.query.tab
      }
    }
  } catch (err) {
    if (!silent) console.error('Fetch Orders Error:', err)
  } finally {
    if (!silent) loadingOrders.value = false
  }
}

const confirmingDeliveryId = ref(null)
const isPostDeliveryModalOpen = ref(false)
const postDeliveryOrder = ref(null)
const postDeliveryTab = ref('rate') // 'rate' | 'issue'
const itemRatings = ref({}) // { [productId]: { rating: number, comment: string, submitted: boolean, error: string } }
const submittingRatings = ref(false)
const issueForm = ref({
  productName: '',
  message: '',
})
const sendingIssue = ref(false)
const issueSent = ref(false)

const openPostDeliveryModal = (order) => {
  postDeliveryOrder.value = order
  postDeliveryTab.value = 'rate'
  const ratingsMap = {}
  for (const item of (order.orderItems || [])) {
    const pid = item.product?._id || item.product
    if (pid && !ratingsMap[pid]) {
      ratingsMap[pid] = {
        productId: pid,
        name: item.name,
        image: item.image,
        rating: 5,
        comment: '',
        submitted: false,
        error: '',
      }
    }
  }
  itemRatings.value = ratingsMap
  issueForm.value = {
    productName: order.orderItems?.[0]?.name || '',
    message: '',
  }
  issueSent.value = false
  isPostDeliveryModalOpen.value = true
}

const submitProductRatings = async () => {
  if (submittingRatings.value) return
  const entries = Object.values(itemRatings.value).filter(r => !r.submitted && r.rating > 0)
  if (entries.length === 0) {
    isPostDeliveryModalOpen.value = false
    return
  }
  submittingRatings.value = true
  let successCount = 0
  try {
    for (const entry of entries) {
      try {
        await api.post(`/products/${entry.productId}/reviews`, {
          rating: entry.rating,
          comment: entry.comment.trim() || `Great ${entry.name}!`,
        })
        entry.submitted = true
        entry.error = ''
        successCount++
      } catch (err) {
        const msg = err.response?.data?.message || 'Failed to submit review'
        if (msg.toLowerCase().includes('already reviewed')) {
          entry.submitted = true
          entry.error = 'Already reviewed'
        } else {
          entry.error = msg
        }
      }
    }
    if (successCount > 0) {
      ui.toast('Thank you for rating your product!', 'success')
    } else if (Object.values(itemRatings.value).every(r => r.submitted)) {
      ui.toast('Your review has already been recorded.', 'info')
    }
  } finally {
    submittingRatings.value = false
  }
}

const sendProductIssueToAdmin = async () => {
  if (sendingIssue.value) return
  if (!issueForm.value.message.trim()) {
    ui.toast('Please describe the product problem', 'error')
    return
  }
  sendingIssue.value = true
  try {
    const order = postDeliveryOrder.value
    const shortId = order?._id ? order._id.slice(-8).toUpperCase() : ''
    const itemPrefix = issueForm.value.productName ? `[${issueForm.value.productName}] ` : ''
    await api.post('/contact', {
      topic: `Order #${shortId} • Product Problem`,
      name: profile.value.fullName || order?.shippingAddress?.fullName || authStore.user?.fullName || 'Customer',
      phone: profile.value.phone || order?.shippingAddress?.phone || '',
      email: profile.value.email || authStore.user?.email || 'customer@nextgen.com',
      message: `${itemPrefix}${issueForm.value.message.trim()}`,
      source: 'web',
    })
    issueSent.value = true
    issueForm.value.message = ''
    ui.toast('Report sent to Admin! We will reply shortly.', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to send report to admin', 'error')
  } finally {
    sendingIssue.value = false
  }
}

const confirmOrderDelivered = async (order) => {
  if (!order.isPaid || !order.isDispatched || order.isDelivered || confirmingDeliveryId.value) return
  confirmingDeliveryId.value = order._id
  try {
    const { data } = await api.put(`/orders/${order._id}/confirm-delivery`)
    const idx = orders.value.findIndex(o => o._id === order._id)
    if (idx !== -1) orders.value[idx] = { ...orders.value[idx], ...data }
    if (selectedOrder.value?._id === order._id) {
      selectedOrder.value = { ...selectedOrder.value, ...data }
    }
    ui.toast('Order marked as delivered! Thank you!', 'success')
    openPostDeliveryModal(orders.value[idx] || { ...order, ...data })
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to mark order as delivered', 'error')
  } finally {
    confirmingDeliveryId.value = null
  }
}

const handleOrderUpdated = (e) => {
  const updated = e?.detail
  if (!updated || !updated._id) {
    fetchOrders()
    return
  }

  const currentUserId = authStore.user?._id || authStore.user?.id
  const orderUserId = typeof updated.user === 'object' ? updated.user?._id : updated.user
  if (currentUserId && orderUserId && String(orderUserId) !== String(currentUserId)) {
    return
  }

  const idx = orders.value.findIndex(o => String(o._id) === String(updated._id))
  if (idx !== -1) {
    orders.value.splice(idx, 1, { ...orders.value[idx], ...updated })
  } else {
    fetchOrders()
  }

  if (selectedOrder.value && String(selectedOrder.value._id) === String(updated._id)) {
    selectedOrder.value = { ...selectedOrder.value, ...updated }
  }
  if (postDeliveryOrder.value && String(postDeliveryOrder.value._id) === String(updated._id)) {
    postDeliveryOrder.value = { ...postDeliveryOrder.value, ...updated }
  }
}

const handleUserUpdate = (e) => {
  const updatedUser = e.detail;
  if (authStore.user && updatedUser._id === authStore.user._id) {
    fetchProfile();
  }
}

let orderSyncInterval = null

// Active Sessions & Devices
const sessions = ref([])
const loadingSessions = ref(false)
const terminatingId = ref(null)
const terminatingOthers = ref(false)
const selectedSessionDetail = ref(null)

const currentSession = computed(() => sessions.value.find(s => s.isCurrent) || null)
const otherSessions = computed(() => sessions.value.filter(s => !s.isCurrent))

const fetchSessions = async () => {
  loadingSessions.value = true
  try {
    const { data } = await api.get('/users/sessions')
    if (data.refreshedToken && authStore.user) {
      authStore.setCredentials({ ...authStore.user, token: data.refreshedToken })
    }
    sessions.value = data.sessions || []
  } catch (err) {
    console.error('Fetch sessions error:', err)
  } finally {
    loadingSessions.value = false
  }
}

const terminateSingleSession = async (sess) => {
  if (!(await ui.confirm('Terminate Session', `Sign out "${sess.deviceName}" (${sess.ipAddress})?`, 'danger'))) {
    return
  }
  terminatingId.value = sess._id
  try {
    await api.delete(`/users/sessions/${sess._id}`)
    sessions.value = sessions.value.filter(s => s._id !== sess._id)
    if (selectedSessionDetail.value?._id === sess._id) {
      selectedSessionDetail.value = null
    }
    ui.toast('Session terminated.', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to terminate session', 'error')
  } finally {
    terminatingId.value = null
  }
}

const terminateAllOtherSessions = async () => {
  if (!(await ui.confirm('Terminate All Other Sessions', 'Sign out all other devices except this one?', 'danger'))) {
    return
  }
  terminatingOthers.value = true
  try {
    await api.delete('/users/sessions')
    sessions.value = sessions.value.filter(s => s.isCurrent)
    ui.toast('All other sessions terminated.', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to terminate sessions', 'error')
  } finally {
    terminatingOthers.value = false
  }
}

const handleSessionCreated = (e) => {
  const incoming = e.detail?.session
  if (!incoming) return
  if (!sessions.value.some(s => s._id === incoming._id)) {
    sessions.value.unshift({ ...incoming, isCurrent: false })
  }
}

const handleSessionTerminated = (e) => {
  const { sessionId, exceptSessionId } = e.detail || {}
  if (sessionId) {
    sessions.value = sessions.value.filter(s => s._id !== sessionId)
    if (selectedSessionDetail.value?._id === sessionId) {
      selectedSessionDetail.value = null
    }
  } else if (exceptSessionId !== undefined) {
    sessions.value = sessions.value.filter(s => s.isCurrent)
    if (selectedSessionDetail.value && !selectedSessionDetail.value.isCurrent) {
      selectedSessionDetail.value = null
    }
  }
}

const handleSessionsSynced = (e) => {
  if (Array.isArray(e.detail)) {
    sessions.value = e.detail
  }
}

onMounted(() => {
  if (route.query.tab) {
    activeTab.value = route.query.tab
  }
  systemStore.initSSE()
  fetchProfile()
  fetchOrders()
  fetchSessions()

  // Listen for real-time order updates from Admin
  window.addEventListener('system:order_updated', handleOrderUpdated)
  window.addEventListener('system:user_updated', handleUserUpdate)
  window.addEventListener('system:session_created', handleSessionCreated)
  window.addEventListener('system:session_terminated', handleSessionTerminated)
  window.addEventListener('system:sessions_synced', handleSessionsSynced)

  // Silent fallback sync every 4s for serverless deployments (e.g. Vercel) where SSE cannot share memory across lambdas
  orderSyncInterval = setInterval(() => {
    if (document.visibilityState === 'visible' && authStore.isAuthenticated) {
      fetchOrders(true)
    }
  }, 4000)
})

onUnmounted(() => {
  window.removeEventListener('system:order_updated', handleOrderUpdated)
  window.removeEventListener('system:user_updated', handleUserUpdate)
  window.removeEventListener('system:session_created', handleSessionCreated)
  window.removeEventListener('system:session_terminated', handleSessionTerminated)
  window.removeEventListener('system:sessions_synced', handleSessionsSynced)
  if (orderSyncInterval) {
    clearInterval(orderSyncInterval)
    orderSyncInterval = null
  }
})

// Avatar upload
const uploadAvatar = async (event) => {
  const file = event.target.files[0]
  if (!file) return

  if (file.size > 2 * 1024 * 1024) {
    ui.toast('Image size must be less than 2MB', 'error')
    return
  }

  isUploading.value = true
  const formData = new FormData()
  formData.append('images', file)

  try {
    const res = await api.post('/upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' }
    })
    const newAvatar = res.data.urls[0]
    profile.value.avatar = newAvatar

    // Instantly save to profile
    await api.put('/users/profile', { image: newAvatar })
    if (authStore.user) {
      authStore.setCredentials({ ...authStore.user, image: newAvatar })
    }
    ui.toast('Profile avatar updated!', 'success')
  } catch (error) {
    ui.toast('Avatar upload failed. Please try again.', 'error')
  } finally {
    isUploading.value = false
  }
}

// Save profile info
const saveProfile = async () => {
  try {
    isSaving.value = true
    const updateData = {
      name: profile.value.fullName,
      phone: profile.value.phone,
      address: profile.value.address,
      telegram: profile.value.telegram,
      is2FAEnabled: is2FAEnabled.value,
      image: profile.value.avatar
    }
    const res = await api.put('/users/profile', updateData)
    if (authStore.user) {
      authStore.setCredentials({ ...authStore.user, ...res.data })
    }
    ui.toast('Profile details saved successfully!', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Failed to update profile', 'error')
  } finally {
    isSaving.value = false
  }
}

// 2FA Setup / Disable Flow
const show2FAModal = ref(false)
const twoFAMode = ref('setup') // 'setup' | 'disable'
const twoFAQr = ref('')
const twoFASecret = ref('')
const twoFACode = ref('')
const twoFALoading = ref(false)

const handleToggle2FA = async () => {
  twoFACode.value = ''
  if (!is2FAEnabled.value) {
    twoFAMode.value = 'setup'
    twoFAQr.value = ''
    twoFASecret.value = ''
    show2FAModal.value = true
    twoFALoading.value = true
    try {
      const { data } = await api.post('/users/2fa/setup')
      twoFAQr.value = data.qrCode
      twoFASecret.value = data.secret
    } catch (err) {
      show2FAModal.value = false
      ui.toast(err.response?.data?.message || 'Failed to generate 2FA QR code', 'error')
    } finally {
      twoFALoading.value = false
    }
  } else {
    twoFAMode.value = 'disable'
    show2FAModal.value = true
  }
}

const verify2FASetup = async () => {
  const code = twoFACode.value.replace(/\s+/g, '')
  if (!/^\d{6}$/.test(code)) {
    ui.toast('Please enter a valid 6-digit code.', 'error')
    return
  }
  twoFALoading.value = true
  try {
    await api.post('/users/2fa/verify-setup', { token: code })
    is2FAEnabled.value = true
    show2FAModal.value = false
    twoFACode.value = ''
    if (authStore.user) {
      authStore.setCredentials({ ...authStore.user, twoFactorEnabled: true })
    }
    ui.toast('Google Authenticator 2FA enabled!', 'success')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Invalid 6-digit code', 'error')
  } finally {
    twoFALoading.value = false
  }
}

const confirmDisable2FA = async () => {
  const code = twoFACode.value.replace(/\s+/g, '')
  if (!/^\d{6}$/.test(code)) {
    ui.toast('Please enter your 6-digit authenticator code.', 'error')
    return
  }
  twoFALoading.value = true
  try {
    await api.post('/users/2fa/disable', { token: code })
    is2FAEnabled.value = false
    show2FAModal.value = false
    twoFACode.value = ''
    if (authStore.user) {
      authStore.setCredentials({ ...authStore.user, twoFactorEnabled: false })
    }
    ui.toast('Two-factor authentication disabled.', 'info')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Invalid 6-digit code', 'error')
  } finally {
    twoFALoading.value = false
  }
}

const copy2FASecret = () => {
  if (!twoFASecret.value) return
  navigator.clipboard.writeText(twoFASecret.value)
  ui.toast('Setup key copied!', 'info')
}

// Quick copy order ID
const copyOrderId = (id) => {
  navigator.clipboard.writeText(id)
  copiedOrderId.value = id
  ui.toast('Order ID copied to clipboard!', 'info')
  setTimeout(() => {
    if (copiedOrderId.value === id) copiedOrderId.value = null
  }, 2000)
}

// Computed stats
const totalSpent = computed(() => {
  return orders.value
    .reduce((sum, order) => sum + (Number(order.totalPrice) || 0), 0)
    .toFixed(2)
})

const completedOrdersCount = computed(() => {
  return orders.value.filter(o => o.isDelivered).length
})

const pendingOrdersCount = computed(() => {
  return orders.value.filter(o => !o.isDelivered).length
})

// Dynamic Date Filter Options
const availableYears = computed(() => {
  const years = new Set(orders.value.map(o => new Date(o.createdAt).getFullYear()))
  return Array.from(years).sort((a, b) => b - a)
})

const availableMonths = computed(() => {
  if (orderYearFilter.value === 'all') return []
  const months = new Set(
    orders.value
      .filter(o => new Date(o.createdAt).getFullYear() === parseInt(orderYearFilter.value))
      .map(o => new Date(o.createdAt).getMonth())
  )
  return Array.from(months).sort((a, b) => a - b)
})

const monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

// Filtered orders
const filteredOrders = computed(() => {
  let list = orders.value

  // Date filtering
  if (orderYearFilter.value !== 'all') {
    list = list.filter(o => new Date(o.createdAt).getFullYear() === parseInt(orderYearFilter.value))
  }
  
  if (orderMonthFilter.value !== 'all') {
    list = list.filter(o => new Date(o.createdAt).getMonth() === parseInt(orderMonthFilter.value))
  }

  // Status filtering
  if (orderStatusFilter.value === 'paid') {
    list = list.filter(o => o.isPaid)
  } else if (orderStatusFilter.value === 'unpaid') {
    list = list.filter(o => !o.isPaid)
  } else if (orderStatusFilter.value === 'delivered') {
    list = list.filter(o => o.isDelivered)
  } else if (orderStatusFilter.value === 'processing') {
    list = list.filter(o => !o.isDelivered)
  }

  // Search filtering
  if (orderSearchQuery.value.trim()) {
    const q = orderSearchQuery.value.toLowerCase().trim()
    list = list.filter(o => {
      const matchId = o._id.toLowerCase().includes(q)
      const matchItem = o.orderItems?.some(item => item.name.toLowerCase().includes(q))
      const matchCourier = o.deliveryCompany?.toLowerCase().includes(q)
      return matchId || matchItem || matchCourier
    })
  }

  return list
})

// Pagination
const currentPage = ref(1)
const itemsPerPage = 5

watch(filteredOrders, () => {
  currentPage.value = 1
})

const totalPages = computed(() => Math.ceil(filteredOrders.value.length / itemsPerPage))

const paginatedOrders = computed(() => {
  const start = (currentPage.value - 1) * itemsPerPage
  const end = start + itemsPerPage
  return filteredOrders.value.slice(start, end)
})

const nextPage = () => {
  if (currentPage.value < totalPages.value) currentPage.value++
}

const prevPage = () => {
  if (currentPage.value > 1) currentPage.value--
}

// Modals
const openReceiptModal = (order) => {
  selectedOrder.value = order
  isReceiptModalOpen.value = true
}

const openTrackingModal = (order) => {
  selectedOrder.value = order
  isTrackingModalOpen.value = true
}

const printReceipt = () => {
  const printArea = document.getElementById('invoice-printable-area');
  if (!printArea) return;

  const iframe = document.createElement('iframe');
  iframe.style.position = 'fixed';
  iframe.style.right = '0';
  iframe.style.bottom = '0';
  iframe.style.width = '0';
  iframe.style.height = '0';
  iframe.style.border = '0';
  document.body.appendChild(iframe);

  const styleTags = Array.from(document.querySelectorAll('style, link[rel="stylesheet"]'))
    .map(el => el.outerHTML)
    .join('\n');

  const doc = iframe.contentWindow.document;
  doc.open();
  doc.write(`
    <!DOCTYPE html>
    <html>
      <head>
        <title>Invoice - Next-Gen</title>
        ${styleTags}
        <style>
          @page { size: letter portrait; margin: 0.5in; }
          body { 
            background: white !important; 
            -webkit-print-color-adjust: exact !important; 
            print-color-adjust: exact !important; 
            margin: 0;
            padding: 0;
          }
        </style>
      </head>
      <body>
        ${printArea.outerHTML}
      </body>
    </html>
  `);
  doc.close();

  setTimeout(() => {
    iframe.contentWindow.focus();
    iframe.contentWindow.print();
    setTimeout(() => {
      document.body.removeChild(iframe);
    }, 1000);
  }, 500);
}

// Format date helper
const formatDate = (dateString) => {
  if (!dateString) return 'N/A'
  const date = new Date(dateString)
  return new Intl.DateTimeFormat('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  }).format(date)
}
</script>

<template>
  <div class="min-h-screen bg-[#F8F9FA] pb-20 pt-8">
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
      
      <!-- ══ HERO PROFILE BANNER SKELETON ══ -->
      <div v-if="loadingProfile" class="bg-indigo-600 rounded-2xl overflow-hidden mb-8 shadow-md animate-pulse">
        <div class="p-5 sm:p-6 lg:p-8">
          <div class="flex flex-col md:flex-row items-center md:items-start justify-between gap-6 w-full">
            <!-- Left: Avatar & Info Skeleton -->
            <div class="flex flex-row items-center md:items-start gap-4 md:gap-6 w-full md:w-auto">
              <div class="w-16 h-16 md:w-24 md:h-24 rounded-2xl bg-indigo-500 shrink-0"></div>
              <div class="text-left flex-1 space-y-2 md:space-y-4 pt-1">
                <div class="w-32 md:w-48 h-6 md:h-8 bg-indigo-500 rounded"></div>
                <div class="flex flex-wrap items-center justify-start gap-2">
                  <div class="w-16 md:w-20 h-5 md:h-6 bg-indigo-500 rounded-md"></div>
                  <div class="w-24 md:w-40 h-5 md:h-6 bg-indigo-500 rounded-md"></div>
                </div>
                <div class="w-24 md:w-32 h-3 md:h-4 bg-indigo-500 rounded"></div>
              </div>
            </div>
            <!-- Stats Skeleton -->
            <div class="flex w-full md:w-auto justify-around md:justify-start gap-2 md:gap-3 mt-2 md:mt-0 pt-4 md:pt-0 border-t border-indigo-500/30 md:border-0">
              <div class="flex-1 md:min-w-[100px] h-12 md:h-[110px] bg-indigo-500/50 rounded-lg"></div>
              <div class="flex-1 md:min-w-[100px] h-12 md:h-[110px] bg-indigo-500/50 rounded-lg"></div>
              <div class="flex-1 md:min-w-[100px] h-12 md:h-[110px] bg-indigo-500/50 rounded-lg"></div>
            </div>
          </div>
        </div>
      </div>

      <!-- ══ HERO PROFILE BANNER ══ -->
      <div v-else class="bg-indigo-600 text-white rounded-2xl overflow-hidden mb-8 shadow-md">
        <div class="p-5 sm:p-6 lg:p-8">
          <div class="flex flex-col md:flex-row items-center md:items-start justify-between gap-6 w-full">
            
            <!-- Left: Identity -->
            <div class="flex flex-row items-center md:items-start gap-3 sm:gap-4 md:gap-6 w-full md:w-auto">
              <!-- Avatar -->
              <div class="relative group/avatar cursor-pointer shrink-0">
                <div class="w-12 h-12 sm:w-16 sm:h-16 md:w-24 md:h-24 rounded-xl sm:rounded-2xl overflow-hidden bg-indigo-700 border-2 border-indigo-400/50 shadow-sm flex items-center justify-center relative transition-all duration-300">
                <img
                  v-if="profile.avatar"
                  :src="profile.avatar"
                  alt="Profile Avatar"
                  class="w-full h-full object-cover"
                />
                <div v-else class="w-full h-full flex items-center justify-center text-xl sm:text-3xl md:text-4xl font-bold text-white uppercase">
                  {{ profile.fullName ? profile.fullName.charAt(0) : 'U' }}
                </div>
                <!-- Uploading Spinner -->
                <div v-if="isUploading" class="absolute inset-0 bg-indigo-900/60 flex items-center justify-center">
                  <Loader2 class="w-6 h-6 text-white animate-spin" />
                </div>
                <!-- Hover Overlay -->
                <div class="absolute inset-0 bg-indigo-900/60 opacity-0 group-hover/avatar:opacity-100 transition-opacity duration-300 flex items-center justify-center">
                  <Camera class="w-5 h-5 md:w-6 md:h-6 text-white" />
                </div>
              </div>
              <input type="file" class="absolute inset-0 w-full h-full opacity-0 cursor-pointer z-10" @change="uploadAvatar" accept="image/*" title="Change Profile Picture" />
              <!-- Online status dot -->
              <div class="absolute -bottom-1 -right-1 md:-bottom-1.5 md:-right-1.5 w-4 h-4 md:w-5 md:h-5 rounded-full bg-emerald-400 border-[3px] md:border-4 border-indigo-600 flex items-center justify-center"></div>
            </div>

              <!-- User Info -->
              <div class="text-left flex-1 space-y-1 sm:space-y-1.5 md:space-y-3 pt-1">
                <div>
                  <h1 class="text-base sm:text-xl md:text-3xl font-bold tracking-tight text-white mb-1 sm:mb-1.5 md:mb-2.5">
                    {{ profile.fullName || 'Customer Profile' }}
                  </h1>
                  <div class="flex flex-wrap items-center justify-start gap-1.5 sm:gap-2">
                    <span
                      v-if="profile.role === 'admin'"
                      class="inline-flex items-center gap-1 sm:gap-1.5 px-1.5 sm:px-2 md:px-2.5 py-0.5 md:py-1 rounded sm:rounded-md text-[8px] sm:text-[10px] md:text-xs font-bold uppercase tracking-widest bg-yellow-400 text-black shadow-sm"
                    >
                      <Sparkles class="w-2.5 h-2.5 sm:w-3 sm:h-3 md:w-3.5 md:h-3.5" /> Admin
                    </span>
                    <span
                      v-else
                      class="inline-flex items-center gap-1 sm:gap-1.5 px-1.5 sm:px-2 md:px-2.5 py-0.5 md:py-1 rounded sm:rounded-md text-[8px] sm:text-[10px] md:text-xs font-bold uppercase tracking-widest bg-white/20 text-white backdrop-blur-sm shadow-sm"
                    >
                      Member
                    </span>
                    <span class="inline-flex items-center gap-1 sm:gap-1.5 px-1.5 sm:px-2 md:px-2.5 py-0.5 md:py-1 rounded sm:rounded-md text-[8px] sm:text-[10px] md:text-xs font-medium bg-indigo-700/50 text-indigo-100 border border-indigo-400/30 backdrop-blur-sm">
                      <Mail class="w-2.5 h-2.5 sm:w-3 sm:h-3 md:w-3.5 md:h-3.5" /> {{ profile.email || 'loading...' }}
                    </span>
                  </div>
                </div>

                <div class="flex flex-wrap items-center justify-start gap-1.5 sm:gap-2 md:gap-3 text-[9px] sm:text-[10px] md:text-sm font-medium text-indigo-200">
                  <span class="flex items-center gap-0.5 sm:gap-1 md:gap-1.5">
                    <Calendar class="w-2.5 h-2.5 sm:w-3 sm:h-3 md:w-4 md:h-4" />
                    Joined {{ profile.createdAt ? new Date(profile.createdAt).getFullYear() : '2026' }}
                  </span>
                  <span class="w-1 h-1 rounded-full bg-indigo-400 hidden sm:block"></span>
                  <span class="flex items-center gap-0.5 sm:gap-1 md:gap-1.5" :class="is2FAEnabled ? 'text-emerald-300' : 'text-amber-300'">
                    <ShieldCheck v-if="is2FAEnabled" class="w-2.5 h-2.5 sm:w-3 sm:h-3 md:w-4 md:h-4" />
                    <ShieldAlert v-else class="w-2.5 h-2.5 sm:w-3 sm:h-3 md:w-4 md:h-4" />
                    2FA {{ is2FAEnabled ? 'Secured' : 'Inactive' }}
                  </span>
                </div>
              </div>
            </div> <!-- End Left -->

            <!-- Right: Stat Cards (Minimal on mobile) -->
            <div class="flex w-full md:w-auto justify-around md:justify-start gap-1 sm:gap-2 md:gap-3 mt-2 md:mt-0 pt-3 sm:pt-4 md:pt-0 border-t border-indigo-500/30 md:border-0">
              
              <div class="flex flex-col items-center justify-center md:bg-indigo-700/40 md:border border-indigo-400/20 rounded-xl px-1 sm:px-2 py-1 md:p-4 md:min-w-[100px]">
                <div class="hidden md:flex w-10 h-10 mx-auto bg-indigo-600 border border-indigo-400/30 rounded-lg items-center justify-center mb-2 shadow-sm">
                  <ShoppingBag class="w-5 h-5 text-white" />
                </div>
                <p class="text-base sm:text-lg md:text-2xl font-bold text-white leading-none">{{ orders.length }}</p>
                <p class="text-[8px] sm:text-[9px] md:text-[11px] font-bold uppercase tracking-widest text-indigo-200 mt-1 md:mt-1.5">Orders</p>
              </div>

              <div class="flex flex-col items-center justify-center md:bg-indigo-700/40 md:border border-indigo-400/20 rounded-xl px-1 sm:px-2 py-1 md:p-4 md:min-w-[100px] border-l border-indigo-500/30 md:border-l-0">
                <div class="hidden md:flex w-10 h-10 mx-auto bg-indigo-600 border border-indigo-400/30 rounded-lg items-center justify-center mb-2 shadow-sm">
                  <span class="font-bold text-white text-lg">$</span>
                </div>
                <p class="text-base sm:text-lg md:text-2xl font-bold text-white leading-none">${{ totalSpent }}</p>
                <p class="text-[8px] sm:text-[9px] md:text-[11px] font-bold uppercase tracking-widest text-indigo-200 mt-1 md:mt-1.5">Spent</p>
              </div>

              <div class="flex flex-col items-center justify-center md:bg-indigo-700/40 md:border border-indigo-400/20 rounded-xl px-1 sm:px-2 py-1 md:p-4 md:min-w-[100px] border-l border-indigo-500/30 md:border-l-0">
                <div class="hidden md:flex w-10 h-10 mx-auto bg-indigo-600 border border-indigo-400/30 rounded-lg items-center justify-center mb-2 shadow-sm">
                  <Package class="w-5 h-5 text-white" />
                </div>
                <p class="text-base sm:text-lg md:text-2xl font-bold text-white leading-none">{{ completedOrdersCount }}</p>
                <p class="text-[8px] sm:text-[9px] md:text-[11px] font-bold uppercase tracking-widest text-indigo-200 mt-1 md:mt-1.5">Delivered</p>
              </div>

            </div>

          </div>
        </div>
      </div><!-- end hero -->

      <!-- TAB NAVIGATION (Classic Underline Style) -->
      <div class="flex items-center gap-4 sm:gap-6 border-b border-gray-200 mb-6 sm:mb-8 overflow-x-auto hide-scrollbar px-2">
        <button
          @click="activeTab = 'orders'"
          class="relative flex items-center gap-1.5 sm:gap-2 py-3 sm:py-4 text-xs sm:text-sm font-semibold transition-colors whitespace-nowrap"
          :class="activeTab === 'orders' ? 'text-indigo-600 border-b-2 border-indigo-600' : 'text-gray-500 hover:text-indigo-600'"
        >
          <ShoppingBag class="w-3.5 h-3.5 sm:w-4 sm:h-4" />
          <span>Order History</span>
          <span
            v-if="orders.length > 0"
            class="ml-1 px-1.5 sm:px-2 py-0.5 text-[9px] sm:text-xs rounded-full font-bold"
            :class="activeTab === 'orders' ? 'bg-indigo-600 text-white' : 'bg-gray-200 text-gray-700'"
          >
            {{ orders.length }}
          </span>
        </button>

        <button
          @click="activeTab = 'profile'"
          class="relative flex items-center gap-1.5 sm:gap-2 py-3 sm:py-4 text-xs sm:text-sm font-semibold transition-colors whitespace-nowrap"
          :class="activeTab === 'profile' ? 'text-indigo-600 border-b-2 border-indigo-600' : 'text-gray-500 hover:text-indigo-600'"
        >
          <User class="w-3.5 h-3.5 sm:w-4 sm:h-4" />
          <span>Personal Info</span>
        </button>

        <button
          @click="activeTab = 'security'"
          class="relative flex items-center gap-1.5 sm:gap-2 py-3 sm:py-4 text-xs sm:text-sm font-semibold transition-colors whitespace-nowrap"
          :class="activeTab === 'security' ? 'text-indigo-600 border-b-2 border-indigo-600' : 'text-gray-500 hover:text-indigo-600'"
        >
          <Shield class="w-3.5 h-3.5 sm:w-4 sm:h-4" />
          <span>Security</span>
        </button>

        <button
          @click="activeTab = 'address'"
          class="relative flex items-center gap-1.5 sm:gap-2 py-3 sm:py-4 text-xs sm:text-sm font-semibold transition-colors whitespace-nowrap"
          :class="activeTab === 'address' ? 'text-indigo-600 border-b-2 border-indigo-600' : 'text-gray-500 hover:text-indigo-600'"
        >
          <MapPin class="w-3.5 h-3.5 sm:w-4 sm:h-4" />
          <span>Address</span>
        </button>
      </div>

      <!-- TAB 1: ORDER HISTORY -->
      <transition name="fade" mode="out-in">
      <div v-if="activeTab === 'orders'" class="space-y-6" key="orders">
        
        <!-- Controls Bar: Filter Chips & Search -->
        <div class="bg-white rounded-xl p-3 sm:p-4 border border-gray-200 flex flex-col lg:flex-row items-stretch lg:items-center justify-between gap-3 sm:gap-4">
          <!-- Filter chips -->
          <div class="flex items-center gap-1.5 sm:gap-2 overflow-x-auto hide-scrollbar pb-1 lg:pb-0">
            <button
              @click="orderStatusFilter = 'all'"
              :class="[
                'px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold transition-all whitespace-nowrap border',
                orderStatusFilter === 'all'
                  ? 'bg-indigo-600 text-white border-indigo-600'
                  : 'bg-white text-gray-600 border-gray-200 hover:border-indigo-300 hover:bg-indigo-50'
              ]"
            >
              All ({{ orders.length }})
            </button>
            <button
              @click="orderStatusFilter = 'paid'"
              :class="[
                'px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1 sm:gap-1.5 border',
                orderStatusFilter === 'paid'
                  ? 'bg-indigo-600 text-white border-indigo-600'
                  : 'bg-white text-gray-600 border-gray-200 hover:border-indigo-300 hover:bg-indigo-50'
              ]"
            >
              <div v-if="orderStatusFilter === 'paid'" class="w-1.5 h-1.5 rounded-full bg-white"></div>
              Paid
            </button>
            <button
              @click="orderStatusFilter = 'unpaid'"
              :class="[
                'px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1 sm:gap-1.5 border',
                orderStatusFilter === 'unpaid'
                  ? 'bg-indigo-600 text-white border-indigo-600'
                  : 'bg-white text-gray-600 border-gray-200 hover:border-indigo-300 hover:bg-indigo-50'
              ]"
            >
              <div v-if="orderStatusFilter === 'unpaid'" class="w-1.5 h-1.5 rounded-full bg-white"></div>
              Pending Pay
            </button>
            <button
              @click="orderStatusFilter = 'processing'"
              :class="[
                'px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1 sm:gap-1.5 border',
                orderStatusFilter === 'processing'
                  ? 'bg-indigo-600 text-white border-indigo-600'
                  : 'bg-white text-gray-600 border-gray-200 hover:border-indigo-300 hover:bg-indigo-50'
              ]"
            >
              <div v-if="orderStatusFilter === 'processing'" class="w-1.5 h-1.5 rounded-full bg-white"></div>
              In Transit ({{ pendingOrdersCount }})
            </button>
            <button
              @click="orderStatusFilter = 'delivered'"
              :class="[
                'px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold transition-all whitespace-nowrap flex items-center gap-1 sm:gap-1.5 border',
                orderStatusFilter === 'delivered'
                  ? 'bg-indigo-600 text-white border-indigo-600'
                  : 'bg-white text-gray-600 border-gray-200 hover:border-indigo-300 hover:bg-indigo-50'
              ]"
            >
              <Check v-if="orderStatusFilter === 'delivered'" class="w-3 h-3 sm:w-3.5 sm:h-3.5" />
              Delivered ({{ completedOrdersCount }})
            </button>
          </div>

          <!-- Date filters (Dynamic) -->
          <div class="flex items-center gap-3 hidden md:flex">
            <select
              v-model="orderYearFilter"
              @change="orderMonthFilter = 'all'"
              class="px-4 py-2 bg-white border border-gray-300 rounded-lg text-sm font-semibold text-gray-700 outline-none focus:border-indigo-600 focus:ring-1 focus:ring-indigo-600 cursor-pointer appearance-none pr-8 relative"
              style="background-image: url('data:image/svg+xml;charset=US-ASCII,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20width%3D%22292.4%22%20height%3D%22292.4%22%3E%3Cpath%20fill%3D%22%2394a3b8%22%20d%3D%22M287%2069.4a17.6%2017.6%200%200%200-13-5.4H18.4c-5%200-9.3%201.8-12.9%205.4A17.6%2017.6%200%200%200%200%2082.2c0%205%201.8%209.3%205.4%2012.9l128%20127.9c3.6%203.6%207.8%205.4%2012.8%205.4s9.2-1.8%2012.8-5.4L287%2095c3.5-3.5%205.4-7.8%205.4-12.8%200-5-1.9-9.2-5.5-12.8z%22%2F%3E%3C%2Fsvg%3E'); background-repeat: no-repeat; background-position: right 0.7rem top 50%; background-size: 0.65rem auto;"
            >
              <option value="all">Any Year</option>
              <option v-for="year in availableYears" :key="year" :value="year">{{ year }}</option>
            </select>

            <select
              v-if="orderYearFilter !== 'all' && availableMonths.length > 0"
              v-model="orderMonthFilter"
              class="px-4 py-2 bg-white border border-gray-300 rounded-lg text-sm font-semibold text-gray-700 outline-none focus:border-indigo-600 focus:ring-1 focus:ring-indigo-600 cursor-pointer appearance-none pr-8 relative"
              style="background-image: url('data:image/svg+xml;charset=US-ASCII,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20width%3D%22292.4%22%20height%3D%22292.4%22%3E%3Cpath%20fill%3D%22%2394a3b8%22%20d%3D%22M287%2069.4a17.6%2017.6%200%200%200-13-5.4H18.4c-5%200-9.3%201.8-12.9%205.4A17.6%2017.6%200%200%200%200%2082.2c0%205%201.8%209.3%205.4%2012.9l128%20127.9c3.6%203.6%207.8%205.4%2012.8%205.4s9.2-1.8%2012.8-5.4L287%2095c3.5-3.5%205.4-7.8%205.4-12.8%200-5-1.9-9.2-5.5-12.8z%22%2F%3E%3C%2Fsvg%3E'); background-repeat: no-repeat; background-position: right 0.7rem top 50%; background-size: 0.65rem auto;"
            >
              <option value="all">Any Month</option>
              <option v-for="monthIndex in availableMonths" :key="monthIndex" :value="monthIndex">
                {{ monthNames[monthIndex] }}
              </option>
            </select>
          </div>

          <!-- Search Input -->
          <div class="relative min-w-[200px] lg:max-w-xs w-full flex-1 md:flex-none">
            <Search class="w-3.5 h-3.5 sm:w-4 sm:h-4 text-gray-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              v-model="orderSearchQuery"
              type="text"
              placeholder="Search by ID, item, or courier..."
              class="w-full pl-9 sm:pl-10 pr-3 sm:pr-4 py-1.5 sm:py-2 bg-white rounded-lg border border-gray-300 text-xs sm:text-sm font-medium focus:border-indigo-600 focus:ring-1 focus:ring-indigo-600 transition-all outline-none text-gray-900 placeholder-gray-400"
            />
          </div>
        </div>

        <!-- Skeleton Loading state -->
        <div v-if="loadingOrders" class="space-y-4 sm:space-y-6">
          <div v-for="i in 3" :key="i" class="bg-white rounded-2xl border border-slate-100 shadow-sm overflow-hidden animate-pulse">
            <!-- Minimal Header Skeleton -->
            <div class="px-4 md:px-6 pt-4 pb-2 sm:pt-5 sm:pb-3 flex flex-col sm:flex-row sm:items-center justify-between gap-2 sm:gap-3">
              <div class="flex items-center gap-3">
                <div class="w-8 h-8 sm:w-10 sm:h-10 rounded-full bg-slate-100 shrink-0"></div>
                <div class="space-y-2">
                  <div class="w-20 sm:w-24 h-3 sm:h-4 bg-slate-100 rounded"></div>
                  <div class="w-24 sm:w-32 h-2 sm:h-3 bg-slate-100 rounded"></div>
                </div>
              </div>
              <div class="flex gap-2 sm:gap-3">
                <div class="w-12 sm:w-16 h-3 sm:h-4 bg-slate-100 rounded"></div>
                <div class="w-12 sm:w-16 h-3 sm:h-4 bg-slate-100 rounded"></div>
              </div>
            </div>
            <!-- Minimal Body Skeleton -->
            <div class="px-4 md:px-6 py-2">
              <div class="flex items-center gap-3 md:gap-4 py-2">
                <div class="w-12 h-12 sm:w-16 sm:h-16 md:w-20 md:h-20 rounded-xl bg-slate-100 shrink-0"></div>
                <div class="flex-1 space-y-2 sm:space-y-2.5">
                  <div class="w-1/3 h-3 sm:h-4 bg-slate-100 rounded"></div>
                  <div class="w-1/4 h-2 sm:h-3 bg-slate-100 rounded"></div>
                </div>
                <div class="w-10 sm:w-12 h-4 sm:h-5 bg-slate-100 rounded"></div>
              </div>
            </div>
            <!-- Minimal Footer Skeleton -->
            <div class="px-4 md:px-6 py-3 sm:py-4 mt-2 bg-slate-50/50 flex flex-col md:flex-row justify-between gap-3 sm:gap-4 border-t border-slate-100">
              <div class="w-1/2 h-6 sm:h-8 bg-slate-100 rounded"></div>
              <div class="w-full md:w-1/3 h-8 sm:h-10 bg-slate-100 rounded"></div>
            </div>
          </div>
        </div>

        <!-- Empty State (No orders) -->
        <div
          v-else-if="filteredOrders.length === 0"
          class="bg-white rounded-xl p-16 text-center border border-gray-200 max-w-3xl mx-auto"
        >
          <div class="w-20 h-20 bg-gray-50 border border-gray-200 text-gray-400 rounded-2xl flex items-center justify-center mx-auto mb-6">
            <Package class="w-10 h-10 stroke-[1.5]" />
          </div>
          <h3 class="text-xl font-bold text-gray-900 mb-2">
            {{ orders.length === 0 ? "You haven't ordered yet" : 'No orders found' }}
          </h3>
          <p class="text-gray-500 text-sm max-w-md mx-auto mb-8">
            {{ orders.length === 0
              ? "Your order history is empty. Discover the latest trends in our shop and grab something awesome today!"
              : "We couldn't find any orders matching your current search or filters. Try adjusting them." }}
          </p>
          <router-link
            v-if="orders.length === 0"
            to="/shop"
            class="inline-flex items-center justify-center gap-2 bg-indigo-600 hover:bg-indigo-700 text-white font-bold px-6 py-3 rounded-lg transition-all"
          >
            <ShoppingBag class="w-4 h-4" />
            <span>Explore Collection</span>
            <ArrowRight class="w-4 h-4" />
          </router-link>
          <button
            v-else
            @click="orderStatusFilter = 'all'; orderSearchQuery = ''"
            class="inline-flex items-center gap-2 bg-white border border-gray-300 hover:bg-gray-50 text-gray-800 font-bold px-6 py-3 rounded-lg transition-colors"
          >
            Clear All Filters
          </button>
        </div>

        <!-- Orders List -->
        <div v-else class="space-y-4 sm:space-y-6">
          <div
            v-for="order in paginatedOrders"
            :key="order._id"
            class="bg-white rounded-2xl border border-slate-100 shadow-sm overflow-hidden"
          >
            <!-- Minimal Order Card Header -->
            <div class="px-4 md:px-6 pt-4 pb-2 sm:pt-5 sm:pb-3 flex flex-col sm:flex-row sm:items-center justify-between gap-2 sm:gap-3">
              <!-- Order ID and Date -->
              <div class="flex items-center gap-2 sm:gap-3">
                <div class="w-8 h-8 sm:w-10 sm:h-10 rounded-full bg-slate-50 border border-slate-100 flex items-center justify-center shrink-0">
                  <ShoppingBag class="w-3.5 h-3.5 sm:w-4 sm:h-4 text-indigo-600" />
                </div>
                <div>
                  <div class="flex items-center gap-1.5 sm:gap-2 mb-0.5">
                    <span class="font-mono text-xs sm:text-sm font-bold text-slate-900 tracking-tight">
                      #{{ order._id.slice(-8).toUpperCase() }}
                    </span>
                    <button
                      @click="copyOrderId(order._id)"
                      title="Copy full Order ID"
                      class="text-slate-400 hover:text-indigo-600 transition-colors"
                    >
                      <Check v-if="copiedOrderId === order._id" class="w-3 h-3 sm:w-3.5 sm:h-3.5 text-emerald-500" />
                      <Copy v-else class="w-3 h-3 sm:w-3.5 sm:h-3.5" />
                    </button>
                  </div>
                  <span class="text-[9px] sm:text-xs text-slate-500 flex items-center gap-1"><Clock class="w-2.5 h-2.5 sm:w-3 sm:h-3"/> {{ formatDate(order.createdAt) }}</span>
                </div>
              </div>
              
              <!-- Badges - minimal dots -->
              <div class="flex flex-wrap items-center gap-1.5 sm:gap-3 mt-1 sm:mt-0">
                <span class="text-[8px] sm:text-[10px] md:text-[11px] font-bold text-slate-500 flex items-center gap-1 uppercase tracking-wider">
                  <Truck class="w-3 h-3 sm:w-3.5 sm:h-3.5" /> {{ order.deliveryCompany || 'Standard' }}
                </span>
                <span class="w-1 h-1 rounded-full bg-slate-200 hidden sm:block"></span>
                <span v-if="order.isPaid" class="flex items-center gap-1 sm:gap-1.5 text-[8px] sm:text-[10px] md:text-[11px] font-bold text-emerald-600 uppercase tracking-wider">
                  <div class="w-1 h-1 sm:w-1.5 sm:h-1.5 rounded-full bg-emerald-500"></div> Paid
                </span>
                <span v-else class="flex items-center gap-1 sm:gap-1.5 text-[8px] sm:text-[10px] md:text-[11px] font-bold text-amber-500 uppercase tracking-wider">
                  <div class="w-1 h-1 sm:w-1.5 sm:h-1.5 rounded-full bg-amber-500"></div> Pending
                </span>
                
                <span v-if="order.isDelivered" class="flex items-center gap-1 sm:gap-1.5 text-[8px] sm:text-[10px] md:text-[11px] font-bold text-indigo-600 uppercase tracking-wider">
                  <div class="w-1 h-1 sm:w-1.5 sm:h-1.5 rounded-full bg-indigo-500"></div> Delivered
                </span>
                <span v-else-if="order.isDispatched" class="flex items-center gap-1 sm:gap-1.5 text-[8px] sm:text-[10px] md:text-[11px] font-bold text-blue-600 uppercase tracking-wider">
                  <div class="w-1 h-1 sm:w-1.5 sm:h-1.5 rounded-full bg-blue-500"></div> Dispatched
                </span>
                <span v-else class="flex items-center gap-1 sm:gap-1.5 text-[8px] sm:text-[10px] md:text-[11px] font-bold text-slate-500 uppercase tracking-wider">
                  <div class="w-1 h-1 sm:w-1.5 sm:h-1.5 rounded-full bg-slate-400"></div> Transit
                </span>
              </div>
            </div>

            <!-- Order Items List -->
            <div class="px-4 md:px-6 py-2">
              <div class="space-y-3">
                <div
                  v-for="(item, idx) in order.orderItems"
                  :key="idx"
                  class="flex items-center gap-2.5 sm:gap-3 md:gap-4 py-1.5 sm:py-2"
                >
                  <!-- Product Image -->
                  <div class="w-12 h-12 sm:w-16 sm:h-16 md:w-20 md:h-20 rounded-xl overflow-hidden bg-slate-50 shrink-0 border border-slate-100">
                    <img
                      :src="item.image || 'https://via.placeholder.com/150'"
                      :alt="item.name"
                      class="w-full h-full object-cover"
                    />
                  </div>

                  <!-- Details -->
                  <div class="min-w-0 flex-1">
                    <h4 class="text-xs sm:text-sm font-bold text-slate-900 truncate">{{ item.name }}</h4>
                    <div class="flex flex-wrap items-center gap-1.5 sm:gap-2 mt-1 sm:mt-1.5">
                      <span class="text-[9px] sm:text-[11px] font-semibold text-slate-500">Qty: {{ item.qty }}</span>
                      <span v-if="item.size" class="text-[9px] sm:text-[11px] font-semibold text-slate-500 border-l border-slate-200 pl-1.5 sm:pl-2">{{ item.size }}</span>
                      <span v-if="item.color" class="flex items-center gap-1 text-[9px] sm:text-[11px] font-semibold text-slate-500 border-l border-slate-200 pl-1.5 sm:pl-2">
                        <span class="w-2 h-2 sm:w-2.5 sm:h-2.5 rounded-full inline-block shadow-sm" :style="{ background: item.color }"></span>
                        {{ item.color }}
                      </span>
                    </div>
                  </div>

                  <!-- Price -->
                  <div class="text-right shrink-0">
                    <p class="text-xs sm:text-sm font-bold text-slate-900">${{ (item.price * item.qty).toFixed(2) }}</p>
                    <p v-if="item.qty > 1" class="text-[8px] sm:text-[10px] text-slate-400 mt-0.5">${{ item.price.toFixed(2) }} ea</p>
                  </div>
                </div>
              </div>
            </div>

            <!-- Minimal Combined Footer -->
            <div class="px-4 md:px-6 py-3 sm:py-4 mt-2 bg-slate-50/50 flex flex-col md:flex-row md:items-center justify-between gap-3 sm:gap-4 border-t border-slate-100">
              <div class="flex items-start gap-2 sm:gap-2.5">
                <MapPin class="w-3.5 h-3.5 sm:w-4 sm:h-4 text-slate-400 mt-0.5 shrink-0" />
                <div>
                  <p class="font-bold text-slate-800 text-[10px] sm:text-xs mb-0.5">
                    {{ order.shippingAddress?.fullName || profile.fullName }} <span class="text-slate-500 font-normal ml-0.5 sm:ml-1">({{ order.shippingAddress?.phone || profile.phone || 'No phone' }})</span>
                  </p>
                  <p class="text-slate-500 text-[9px] sm:text-[11px] max-w-[240px] sm:max-w-xs truncate">
                    {{ order.shippingAddress?.address || 'Standard Address' }}
                  </p>
                </div>
              </div>
              
              <div class="flex items-center justify-between md:justify-end w-full md:w-auto gap-4 sm:gap-5 mt-1 sm:mt-0">
                <div class="flex flex-col text-left md:text-right">
                  <span class="text-[8px] sm:text-[10px] font-bold uppercase tracking-widest text-slate-400 mb-0.5">Total Paid</span>
                  <div class="flex items-baseline gap-1 sm:gap-1.5">
                    <span class="text-base sm:text-lg font-black text-slate-900 leading-none">${{ Number(order.totalPrice).toFixed(2) }}</span>
                  </div>
                </div>
                <!-- Action buttons -->
                <div class="flex items-center gap-1.5 sm:gap-2 shrink-0">
                  <button
                    v-if="order.isPaid && order.isDispatched && !order.isDelivered"
                    @click="confirmOrderDelivered(order)"
                    :disabled="confirmingDeliveryId === order._id"
                    class="px-2.5 sm:px-3 md:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold bg-emerald-600 hover:bg-emerald-700 text-white transition-colors flex items-center gap-1 sm:gap-1.5 disabled:opacity-50"
                  >
                    <CheckCircle2 class="w-3 h-3 sm:w-3.5 sm:h-3.5" />
                    <span>{{ confirmingDeliveryId === order._id ? 'Updating...' : 'Mark as Delivered' }}</span>
                  </button>
                  <button
                    @click="openTrackingModal(order)"
                    class="px-2.5 sm:px-3 md:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold bg-white border border-slate-200 hover:bg-slate-50 text-slate-700 transition-colors"
                  >
                    Track
                  </button>
                  <button
                    @click="openReceiptModal(order)"
                    class="px-2.5 sm:px-3 md:px-4 py-1.5 sm:py-2 rounded-lg text-[10px] sm:text-xs font-bold bg-indigo-600 hover:bg-indigo-700 text-white transition-colors flex items-center gap-1 sm:gap-1.5"
                  >
                    <ExternalLink class="w-3 h-3 sm:w-3.5 sm:h-3.5" />
                    <span class="hidden sm:inline">Receipt</span>
                  </button>
                </div>
              </div>
            </div>
          </div>

          <!-- Pagination Controls -->
          <div v-if="totalPages > 1" class="flex items-center justify-between pt-6">
            <span class="text-sm text-gray-500">
              Showing <span class="font-bold text-black">{{ ((currentPage - 1) * itemsPerPage) + 1 }}</span> to 
              <span class="font-bold text-black">{{ Math.min(currentPage * itemsPerPage, filteredOrders.length) }}</span> of 
              <span class="font-bold text-black">{{ filteredOrders.length }}</span>
            </span>
            <div class="flex items-center gap-2">
              <button
                @click="prevPage"
                :disabled="currentPage === 1"
                class="p-2 rounded-lg border border-gray-300 text-gray-600 hover:bg-gray-50 disabled:opacity-50 disabled:cursor-not-allowed transition-all"
              >
                <ChevronLeft class="w-4 h-4" />
              </button>
              
              <div class="flex items-center gap-1">
                <button
                  v-for="page in totalPages"
                  :key="page"
                  @click="currentPage = page"
                  :class="[
                    'w-8 h-8 rounded-lg text-sm font-bold transition-all',
                    currentPage === page
                      ? 'bg-indigo-600 text-white'
                      : 'text-gray-600 hover:bg-gray-100'
                  ]"
                >
                  {{ page }}
                </button>
              </div>

              <button
                @click="nextPage"
                :disabled="currentPage === totalPages"
                class="p-2 rounded-lg border border-gray-300 text-gray-600 hover:bg-gray-50 disabled:opacity-50 disabled:cursor-not-allowed transition-all"
              >
                <ChevronRight class="w-4 h-4" />
              </button>
            </div>
          </div>
        </div>

      </div>
      </transition>

      <!-- TAB 2: PERSONAL INFO -->
      <transition name="fade" mode="out-in">
      <div v-if="activeTab === 'profile'" class="space-y-6" key="profile">
        <div class="bg-white/90 backdrop-blur-xl rounded-3xl p-5 sm:p-10 border border-indigo-100/50 shadow-2xl shadow-indigo-100/40 relative overflow-hidden">
          <!-- Decorative Background Blobs -->
          <div class="absolute -top-40 -right-40 w-80 h-80 bg-indigo-400/10 rounded-full blur-3xl"></div>
          <div class="absolute -bottom-40 -left-40 w-80 h-80 bg-violet-400/10 rounded-full blur-3xl"></div>

          <div class="relative z-10 pb-4 sm:pb-6 mb-5 sm:mb-8 border-b border-indigo-100/60">
            <h2 class="text-lg sm:text-2xl font-black text-slate-900 tracking-tight flex items-center gap-2">
              <User class="w-6 h-6 text-indigo-600" />
              Personal Information
            </h2>
            <p class="text-xs sm:text-sm text-slate-500 mt-1.5">Manage your personal identity, contact details, and account name.</p>
          </div>

          <form @submit.prevent="saveProfile" class="relative z-10 space-y-6 sm:space-y-8">
            <div class="grid grid-cols-1 md:grid-cols-2 gap-x-8 gap-y-5 sm:gap-y-6">
              
              <!-- Full Name -->
              <div class="space-y-1.5 sm:space-y-2">
                <label class="block text-[10px] sm:text-xs font-bold uppercase tracking-widest text-slate-500">
                  Full Name
                </label>
                <div class="relative group">
                  <User class="w-4 h-4 sm:w-5 sm:h-5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 group-focus-within:text-indigo-600 transition-colors" />
                  <input
                    v-model="profile.fullName"
                    type="text"
                    required
                    class="w-full pl-9 sm:pl-10 pr-3 sm:pr-4 py-2 sm:py-3 bg-slate-50/50 rounded-xl border border-slate-200 text-xs sm:text-sm font-semibold text-slate-900 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 transition-all outline-none"
                  />
                </div>
              </div>

              <!-- Email (Read only) -->
              <div class="space-y-1.5 sm:space-y-2">
                <div class="flex items-center justify-between">
                  <label class="block text-[10px] sm:text-xs font-bold uppercase tracking-widest text-slate-500">
                    Email Address
                  </label>
                  <span class="text-[8px] sm:text-[10px] font-bold bg-slate-100 text-slate-500 px-1.5 py-0.5 rounded uppercase tracking-wider">Locked</span>
                </div>
                <div class="relative group">
                  <Mail class="w-4 h-4 sm:w-5 sm:h-5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 group-focus-within:text-indigo-600 transition-colors" />
                  <input
                    v-model="profile.email"
                    type="email"
                    readonly
                    class="w-full pl-9 sm:pl-10 pr-3 sm:pr-4 py-2 sm:py-3 bg-slate-50 rounded-xl border border-slate-200 text-xs sm:text-sm font-semibold text-slate-600 outline-none cursor-not-allowed opacity-80"
                  />
                </div>
              </div>

              <!-- Phone Number -->
              <div class="space-y-1.5 sm:space-y-2">
                <label class="block text-[10px] sm:text-xs font-bold uppercase tracking-widest text-slate-500">
                  Phone Number
                </label>
                <div class="relative group">
                  <Phone class="w-4 h-4 sm:w-5 sm:h-5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 group-focus-within:text-indigo-600 transition-colors" />
                  <input
                    v-model="profile.phone"
                    type="tel"
                    placeholder="e.g. 012 345 678"
                    class="w-full pl-9 sm:pl-10 pr-3 sm:pr-4 py-2 sm:py-3 bg-slate-50/50 rounded-xl border border-slate-200 text-xs sm:text-sm font-semibold text-slate-900 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 transition-all outline-none"
                  />
                </div>
                <p class="text-[10px] sm:text-xs text-slate-500">Used by courier drivers for delivery arrival notifications.</p>
              </div>

              <!-- Telegram Username -->
              <div class="space-y-1.5 sm:space-y-2">
                <label class="block text-[10px] sm:text-xs font-bold uppercase tracking-widest text-slate-500">
                  Telegram Username
                </label>
                <div class="relative group">
                  <Send class="w-4 h-4 sm:w-5 sm:h-5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 group-focus-within:text-indigo-600 transition-colors" />
                  <input
                    v-model="profile.telegram"
                    type="text"
                    placeholder="e.g. @username"
                    class="w-full pl-9 sm:pl-10 pr-3 sm:pr-4 py-2 sm:py-3 bg-slate-50/50 rounded-xl border border-slate-200 text-xs sm:text-sm font-semibold text-slate-900 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 transition-all outline-none"
                  />
                </div>
                <p class="text-[10px] sm:text-xs text-slate-500">Allows customer care to share dispatch tracking slips directly.</p>
              </div>

              <!-- Full Address -->
              <div class="md:col-span-2 space-y-1.5 sm:space-y-2">
                <label class="block text-[10px] sm:text-xs font-bold uppercase tracking-widest text-slate-500">
                  Primary Delivery Address
                </label>
                <div class="relative group">
                  <MapPin class="w-4 h-4 sm:w-5 sm:h-5 text-slate-400 absolute left-3 top-3.5 group-focus-within:text-indigo-600 transition-colors" />
                  <textarea
                    v-model="profile.address"
                    rows="3"
                    placeholder="Street #, Sangkat/Khan, Province or City"
                    class="w-full pl-9 sm:pl-10 pr-3 sm:pr-4 py-3 bg-slate-50/50 rounded-xl border border-slate-200 text-xs sm:text-sm font-semibold text-slate-900 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 outline-none transition-all resize-none"
                  ></textarea>
                </div>
              </div>

            </div>

            <div class="pt-6 sm:pt-8 border-t border-indigo-100/60 flex justify-end">
              <button
                type="submit"
                :disabled="isSaving"
                class="inline-flex items-center gap-2 bg-gradient-to-r from-indigo-600 to-violet-600 hover:from-indigo-700 hover:to-violet-700 disabled:opacity-50 text-white px-8 py-3.5 rounded-xl text-sm font-bold transition-all shadow-lg shadow-indigo-600/30 hover:shadow-indigo-600/50 hover:-translate-y-0.5"
              >
                <Loader2 v-if="isSaving" class="w-4 h-4 sm:w-5 sm:h-5 animate-spin" />
                <Save v-else class="w-4 h-4 sm:w-5 sm:h-5" />
                <span>{{ isSaving ? 'Saving Changes...' : 'Save Profile Changes' }}</span>
              </button>
            </div>
          </form>
        </div>
      </div>
      </transition>

      <!-- TAB 3: SECURITY & 2FA -->
      <transition name="fade" mode="out-in">
      <div v-if="activeTab === 'security'" class="space-y-6" key="security">
        <div class="bg-white/90 backdrop-blur-xl rounded-3xl p-5 sm:p-10 border border-indigo-100/50 shadow-2xl shadow-indigo-100/40 relative overflow-hidden">
          <!-- Decorative Background Blobs -->
          <div class="absolute -top-40 -right-40 w-80 h-80 bg-indigo-400/10 rounded-full blur-3xl"></div>
          <div class="absolute -bottom-40 -left-40 w-80 h-80 bg-violet-400/10 rounded-full blur-3xl"></div>

          <div class="relative z-10 pb-4 sm:pb-6 mb-5 sm:mb-8 border-b border-indigo-100/60">
            <h2 class="text-lg sm:text-2xl font-black text-slate-900 tracking-tight flex items-center gap-2">
              <Shield class="w-6 h-6 text-indigo-600" />
              Account Security
            </h2>
            <p class="text-xs sm:text-sm text-slate-500 mt-1.5">Protect your account and purchases with multi-factor verification.</p>
          </div>

          <!-- 2FA Card -->
          <div class="relative z-10 p-5 sm:p-8 bg-white/60 border border-indigo-100/60 shadow-lg shadow-indigo-100/20 backdrop-blur-md rounded-2xl flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 sm:gap-6 mb-4 sm:mb-6 hover:-translate-y-1 transition-all duration-300">
            <div class="flex items-start gap-4 sm:gap-5 w-full sm:w-auto">
              <div :class="[
                'w-10 h-10 sm:w-12 sm:h-12 rounded-xl flex items-center justify-center shrink-0 border-2 transition-colors duration-500 shadow-inner',
                is2FAEnabled ? 'bg-emerald-50 border-emerald-400 text-emerald-600' : 'bg-slate-50 border-slate-200 text-slate-400'
              ]">
                <ShieldCheck v-if="is2FAEnabled" class="w-5 h-5 sm:w-6 sm:h-6" />
                <ShieldAlert v-else class="w-5 h-5 sm:w-6 sm:h-6" />
              </div>
              <div class="flex-1">
                <div class="flex flex-wrap items-center gap-2 sm:gap-3 mb-1.5">
                  <h3 class="text-sm sm:text-base font-bold text-slate-900">Two-Factor Authentication (2FA)</h3>
                  <span
                    :class="[
                      'px-2 py-0.5 rounded text-[9px] sm:text-[10px] font-bold uppercase tracking-widest shadow-sm',
                      is2FAEnabled ? 'bg-emerald-500 text-white shadow-emerald-500/30' : 'bg-slate-200 text-slate-600'
                    ]"
                  >
                    {{ is2FAEnabled ? 'Enabled' : 'Disabled' }}
                  </span>
                </div>
                <p class="text-[11px] sm:text-sm text-slate-500 max-w-xl leading-relaxed">
                  Require a dynamic one-time verification token on login attempts to keep your payment details and order deliveries protected.
                </p>
              </div>
            </div>

            <!-- Toggle switch -->
            <button
              type="button"
              role="switch"
              :aria-checked="is2FAEnabled"
              @click="handleToggle2FA"
              :class="[
                'relative inline-flex items-center shrink-0 self-end sm:self-auto mt-2 sm:mt-0 w-12 sm:w-14 h-6 sm:h-7 rounded-full transition-colors cursor-pointer focus:outline-none',
                is2FAEnabled ? 'bg-indigo-600 shadow-lg shadow-indigo-600/25' : 'bg-slate-200'
              ]"
            >
              <span
                :class="[
                  'inline-block w-5 sm:w-[22px] h-5 sm:h-[22px] bg-white rounded-full shadow-sm transform transition-transform',
                  is2FAEnabled ? 'translate-x-6 sm:translate-x-7' : 'translate-x-0.5 sm:translate-x-1'
                ]"
              ></span>
            </button>
          </div>

          <!-- Password Info -->
          <div class="relative z-10 p-5 sm:p-8 bg-gradient-to-r from-slate-50 to-indigo-50/30 rounded-2xl border border-indigo-100/50 flex flex-wrap items-center justify-between gap-4 shadow-sm">
            <div class="flex items-center gap-3 sm:gap-4">
              <div class="w-8 h-8 sm:w-12 sm:h-12 rounded-xl bg-white border border-indigo-100 shadow-sm flex items-center justify-center text-indigo-600 shrink-0">
                <Key class="w-4 h-4 sm:w-5 sm:h-5" />
              </div>
              <div>
                <h4 class="text-xs sm:text-sm font-bold text-slate-900">Authentication Method</h4>
                <p class="text-[10px] sm:text-xs text-slate-500 mt-1">
                  Securely authenticated via Email or Google Sign-In.
                </p>
              </div>
            </div>
            <span class="inline-flex items-center gap-1.5 text-[10px] sm:text-xs font-bold px-3 py-1.5 rounded-lg bg-white border border-emerald-100 text-slate-700 shadow-sm">
              <div class="w-2 h-2 rounded-full bg-emerald-500 shadow-[0_0_8px_rgba(16,185,129,0.8)] animate-pulse"></div>
              Active Session
            </span>
          </div>

          <!-- Active Sessions & Devices Management -->
          <div class="relative z-10 mt-6 p-5 sm:p-8 bg-white rounded-2xl border border-slate-200/90 shadow-xs">
            <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-4 mb-5 border-b border-slate-100">
              <div>
                <h4 class="text-sm sm:text-base font-bold text-slate-900">Active Sessions & Devices</h4>
                <p class="text-[11px] sm:text-xs text-slate-500 mt-0.5">
                  Manage your current device and other signed-in sessions. Terminate any unrecognized device immediately.
                </p>
              </div>
              <div class="flex items-center gap-2 shrink-0">
                <button
                  type="button"
                  @click="fetchSessions"
                  :disabled="loadingSessions"
                  class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 transition cursor-pointer disabled:opacity-50"
                >
                  <RefreshCw :class="{ 'animate-spin': loadingSessions }" class="w-3.5 h-3.5" />
                  <span>Refresh</span>
                </button>
                <button
                  v-if="otherSessions.length > 0"
                  type="button"
                  @click="terminateAllOtherSessions"
                  :disabled="terminatingOthers"
                  class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-rose-600 hover:bg-rose-700 text-white text-xs font-semibold transition cursor-pointer disabled:opacity-50"
                >
                  <LogOut class="w-3.5 h-3.5" />
                  <span>{{ terminatingOthers ? 'Terminating...' : 'Terminate All Other' }}</span>
                </button>
              </div>
            </div>

            <div v-if="loadingSessions && !sessions.length" class="py-8 text-center text-xs text-slate-400">
              Loading active sessions...
            </div>

            <div v-else class="space-y-6">
              <!-- Current Device -->
              <div v-if="currentSession">
                <p class="text-[11px] font-bold uppercase tracking-wider text-slate-400 mb-2.5">
                  Current Device
                </p>
                <div class="p-4 rounded-xl bg-emerald-50/40 border border-emerald-200/80 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                  <div class="flex items-start sm:items-center gap-3.5">
                    <div class="w-10 h-10 rounded-xl bg-white border border-emerald-200 text-emerald-600 flex items-center justify-center shrink-0">
                      <Smartphone v-if="currentSession.deviceType === 'mobile'" class="w-5 h-5" />
                      <Tablet v-else-if="currentSession.deviceType === 'tablet'" class="w-5 h-5" />
                      <Monitor v-else class="w-5 h-5" />
                    </div>
                    <div>
                      <div class="flex flex-wrap items-center gap-2">
                        <span class="text-sm font-bold text-slate-900">{{ currentSession.deviceName }}</span>
                        <span class="px-2 py-0.5 rounded-md text-[10px] font-bold uppercase tracking-wider bg-emerald-100 text-emerald-700">
                          This Device
                        </span>
                      </div>
                      <p class="text-xs text-slate-500 mt-0.5">
                        IP: {{ currentSession.ipAddress || 'Unknown' }} · {{ (currentSession.loginMethod || 'email').toUpperCase() }} · Active {{ formatDate(currentSession.lastActiveAt) }}
                      </p>
                    </div>
                  </div>
                  <button
                    type="button"
                    @click="selectedSessionDetail = currentSession"
                    class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 transition cursor-pointer self-start sm:self-center"
                  >
                    <Info class="w-3.5 h-3.5" />
                    <span>Details</span>
                  </button>
                </div>
              </div>

              <!-- Other Devices -->
              <div>
                <p class="text-[11px] font-bold uppercase tracking-wider text-slate-400 mb-2.5">
                  Other Active Devices ({{ otherSessions.length }})
                </p>

                <div
                  v-if="otherSessions.length === 0"
                  class="p-5 rounded-xl bg-slate-50 border border-slate-200/80 text-center text-xs text-slate-500"
                >
                  No other devices are currently signed into your account.
                </div>

                <div v-else class="space-y-2.5">
                  <div
                    v-for="sess in otherSessions"
                    :key="sess._id"
                    class="p-4 rounded-xl bg-slate-50/70 border border-slate-200/80 flex flex-col sm:flex-row sm:items-center justify-between gap-3"
                  >
                    <div class="flex items-start sm:items-center gap-3.5">
                      <div class="w-10 h-10 rounded-xl bg-white border border-slate-200 text-slate-600 flex items-center justify-center shrink-0">
                        <Smartphone v-if="sess.deviceType === 'mobile'" class="w-5 h-5" />
                        <Tablet v-else-if="sess.deviceType === 'tablet'" class="w-5 h-5" />
                        <Monitor v-else class="w-5 h-5" />
                      </div>
                      <div>
                        <p class="text-sm font-bold text-slate-900">{{ sess.deviceName }}</p>
                        <p class="text-xs text-slate-500 mt-0.5">
                          IP: {{ sess.ipAddress || 'Unknown' }} · {{ (sess.loginMethod || 'email').toUpperCase() }} · Last active {{ formatDate(sess.lastActiveAt) }}
                        </p>
                      </div>
                    </div>
                    <div class="flex items-center gap-2 self-end sm:self-center">
                      <button
                        type="button"
                        @click="selectedSessionDetail = sess"
                        class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-200 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 transition cursor-pointer"
                      >
                        <Info class="w-3.5 h-3.5" />
                        <span>Details</span>
                      </button>
                      <button
                        type="button"
                        @click="terminateSingleSession(sess)"
                        :disabled="terminatingId === sess._id"
                        class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-rose-50 hover:bg-rose-600 text-rose-600 hover:text-white border border-rose-200 text-xs font-semibold transition cursor-pointer disabled:opacity-50"
                      >
                        <LogOut class="w-3.5 h-3.5" />
                        <span>{{ terminatingId === sess._id ? 'Ending...' : 'Terminate' }}</span>
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      </transition>

      <!-- TAB 4: SHIPPING ADDRESS -->
      <transition name="fade" mode="out-in">
      <div v-if="activeTab === 'address'" class="space-y-6" key="address">
        <div class="bg-white rounded-2xl p-5 sm:p-8 border border-slate-200/90 shadow-xs">
          <div class="flex flex-col sm:flex-row sm:items-center justify-between pb-4 sm:pb-5 mb-5 sm:mb-6 border-b border-slate-100 gap-3 sm:gap-4">
            <div>
              <h2 class="text-lg sm:text-xl font-bold text-slate-900 tracking-tight flex items-center gap-2">
                <MapPin class="w-5 h-5 text-blue-600" />
                Default Shipping Address
              </h2>
              <p class="text-xs sm:text-sm text-slate-500 mt-1">Used as your default destination at checkout.</p>
            </div>
            <button
              @click="activeTab = 'profile'"
              class="inline-flex items-center gap-1.5 bg-white border border-slate-200 hover:border-blue-300 hover:bg-indigo-50/60 text-slate-700 hover:text-blue-700 text-xs sm:text-sm font-semibold px-3.5 py-2 rounded-xl transition-colors w-max cursor-pointer"
            >
              <Edit3 class="w-3.5 h-3.5" />
              <span>Edit Address</span>
            </button>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-5">
            <!-- Address Card -->
            <div class="p-5 sm:p-6 rounded-xl bg-slate-50/70 border border-slate-200/90 flex flex-col justify-between">
              <div>
                <div class="flex items-center justify-between gap-2 mb-3">
                  <div class="flex items-center gap-2.5 text-slate-900 font-bold text-base">
                    <div class="w-8 h-8 rounded-lg bg-blue-50 text-blue-600 border border-blue-100 flex items-center justify-center shrink-0">
                      <MapPin class="w-4 h-4" />
                    </div>
                    <span>{{ profile.fullName || 'Default Contact' }}</span>
                  </div>
                  <span class="px-2 py-0.5 bg-blue-50 text-blue-700 border border-blue-200 rounded-md text-[10px] font-bold uppercase tracking-wider">
                    Primary
                  </span>
                </div>

                <p class="text-xs sm:text-sm text-slate-600 mb-5 whitespace-pre-line leading-relaxed min-h-[2.75rem]">
                  {{ profile.address || 'No full address specified yet. Click Edit Address to set your location.' }}
                </p>
              </div>

              <div class="pt-4 border-t border-slate-200/80 flex flex-wrap items-center gap-2.5 text-xs font-medium text-slate-700">
                <span class="inline-flex items-center gap-1.5 bg-white border border-slate-200 px-2.5 py-1.5 rounded-lg">
                  <Phone class="w-3.5 h-3.5 text-slate-400" />
                  {{ profile.phone || 'No phone set' }}
                </span>
                <span v-if="profile.telegram" class="inline-flex items-center gap-1.5 bg-white border border-slate-200 px-2.5 py-1.5 rounded-lg">
                  <Send class="w-3.5 h-3.5 text-slate-400" />
                  @{{ profile.telegram.replace('@', '') }}
                </span>
              </div>
            </div>

            <!-- Courier Info Box -->
            <div class="p-5 sm:p-6 rounded-xl border border-slate-200/90 bg-white flex flex-col justify-between">
              <div>
                <div class="flex items-center gap-2.5 text-slate-900 font-bold text-base mb-2.5">
                  <div class="w-8 h-8 rounded-lg bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
                    <Truck class="w-4 h-4" />
                  </div>
                  <span>Delivery Coverage</span>
                </div>
                <p class="text-xs sm:text-sm text-slate-500 leading-relaxed">
                  Orders are packed and dispatched within 24 hours across all 25 provinces via Vireak Buntham &amp; J&amp;T Express.
                </p>
              </div>
              <div class="mt-5 pt-4 border-t border-slate-100 flex items-center justify-between gap-2">
                <span class="text-[11px] font-semibold uppercase tracking-wider text-slate-400">Standard Rate</span>
                <span class="font-bold text-slate-900 text-xs sm:text-sm bg-slate-100 px-2.5 py-1 rounded-lg">
                  $1.50 (PP) / $2.00 (Prov)
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      </transition>

    </div>

    <!-- ORDER RECEIPT / INVOICE MODAL -->
    <div
      v-if="isReceiptModalOpen && selectedOrder"
      class="fixed inset-0 z-[100] flex items-start justify-center p-4 sm:p-6 bg-slate-900/60 backdrop-blur-sm overflow-y-auto"
    >
      <div class="bg-white rounded-2xl max-w-3xl w-full shadow-2xl border border-slate-200 overflow-hidden print:shadow-none print:border-none print:rounded-none my-auto sm:my-8 print:my-0">
        
        <!-- Modal Top Bar (Hidden on Print) -->
        <div class="bg-slate-50 border-b border-slate-200 px-6 py-3.5 flex items-center justify-between print:hidden">
          <h3 class="text-sm font-semibold text-slate-800">Invoice</h3>
          <button
            @click="isReceiptModalOpen = false"
            class="p-1 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-200/60 transition-colors cursor-pointer"
            aria-label="Close invoice"
          >
            <X class="w-4 h-4" />
          </button>
        </div>

        <!-- Printable Invoice Area -->
        <div class="p-6 sm:p-10 bg-white" id="invoice-printable-area">
          
          <!-- Invoice Header -->
          <div class="flex flex-col sm:flex-row justify-between items-start gap-6 pb-7 border-b border-slate-200">
            <div>
              <!-- Brand Logo (Matches MainLayout Header) -->
              <div class="inline-flex flex-col">
                <span class="text-2xl font-black text-slate-900 tracking-tight leading-none uppercase" style="font-family: 'Montserrat', sans-serif;">
                  Next-Gen
                </span>
                <span class="text-[10px] font-bold uppercase tracking-[0.22em] text-slate-400 mt-1" style="font-family: 'Syncopate', sans-serif;">
                  Streetwear
                </span>
              </div>
              <p class="text-xs text-slate-500 mt-3 leading-relaxed">
                Street 302, BKK1, Phnom Penh 120102<br />
                support@nextgen.com · +855 12 345 678
              </p>
            </div>

            <div class="text-left sm:text-right w-full sm:w-auto">
              <p class="text-xs font-semibold uppercase tracking-widest text-slate-400">Invoice</p>
              <p class="text-lg font-bold font-mono text-slate-900 mt-0.5">
                #{{ selectedOrder._id.slice(-8).toUpperCase() }}
              </p>
              <span
                :class="selectedOrder.isPaid
                  ? 'bg-emerald-50 text-emerald-700 border-emerald-200'
                  : 'bg-amber-50 text-amber-700 border-amber-200'"
                class="inline-block mt-2 px-2.5 py-0.5 rounded-md text-[11px] font-semibold uppercase tracking-wider border"
              >
                {{ selectedOrder.isPaid ? 'Paid' : 'Pending' }}
              </span>
            </div>
          </div>

          <!-- Billing & Payment Metadata -->
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-6 py-7 border-b border-slate-100">
            <div>
              <p class="text-[11px] font-semibold text-slate-400 uppercase tracking-wider mb-2">Billed To</p>
              <h4 class="font-semibold text-slate-900 text-sm">
                {{ selectedOrder.shippingAddress?.fullName || profile.fullName }}
              </h4>
              <p class="text-xs text-slate-600 mt-1 max-w-xs leading-relaxed">
                {{ selectedOrder.shippingAddress?.address || 'Standard Address' }}
              </p>
              <p class="text-xs text-slate-600 mt-0.5">
                {{ selectedOrder.shippingAddress?.phone || profile.phone }}
              </p>
            </div>
            
            <div class="sm:text-right">
              <p class="text-[11px] font-semibold text-slate-400 uppercase tracking-wider mb-2">Details</p>
              <dl class="space-y-1.5 text-xs">
                <div class="flex justify-between sm:justify-end sm:gap-6">
                  <dt class="text-slate-500">Date issued</dt>
                  <dd class="font-medium text-slate-900">{{ formatDate(selectedOrder.createdAt) }}</dd>
                </div>
                <div class="flex justify-between sm:justify-end sm:gap-6">
                  <dt class="text-slate-500">Payment method</dt>
                  <dd class="font-medium text-slate-900 capitalize">{{ selectedOrder.paymentMethod || 'Bakong KHQR' }}</dd>
                </div>
                <div class="flex justify-between sm:justify-end sm:gap-6">
                  <dt class="text-slate-500">Status</dt>
                  <dd :class="selectedOrder.isPaid ? 'text-emerald-700' : 'text-amber-700'" class="font-semibold">
                    {{ selectedOrder.isPaid ? 'Paid' : 'Pending' }}
                  </dd>
                </div>
              </dl>
            </div>
          </div>

          <!-- Line Items Table -->
          <div class="mt-6">
            <div class="overflow-x-auto">
              <table class="w-full text-left border-collapse min-w-[480px]">
                <thead>
                  <tr class="border-b border-slate-200 text-[11px] font-semibold uppercase tracking-wider text-slate-500">
                    <th class="py-3 pr-4 w-full">Item</th>
                    <th class="py-3 px-4 text-center whitespace-nowrap">Qty</th>
                    <th class="py-3 px-4 text-right whitespace-nowrap">Unit Price</th>
                    <th class="py-3 pl-4 text-right whitespace-nowrap">Amount</th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-slate-100 text-sm">
                  <tr v-for="(item, i) in selectedOrder.orderItems" :key="i">
                    <td class="py-4 pr-4">
                      <div class="flex items-center gap-3">
                        <div class="w-10 h-10 rounded-lg bg-slate-100 border border-slate-200 overflow-hidden shrink-0 hidden sm:block">
                          <img :src="item.image" class="w-full h-full object-cover" />
                        </div>
                        <div>
                          <p class="font-semibold text-slate-900 text-sm">{{ item.name }}</p>
                          <p class="text-xs text-slate-500 mt-0.5" v-if="item.size || item.color">
                            {{ [item.size ? `Size: ${item.size}` : '', (item.color && item.color.toLowerCase() !== 'default') ? `Color: ${item.color}` : ''].filter(Boolean).join(' · ') }}
                          </p>
                        </div>
                      </div>
                    </td>
                    <td class="py-4 px-4 text-center text-slate-700 tabular-nums">{{ item.qty }}</td>
                    <td class="py-4 px-4 text-right text-slate-700 tabular-nums">${{ Number(item.price).toFixed(2) }}</td>
                    <td class="py-4 pl-4 text-right font-semibold text-slate-900 tabular-nums">${{ (item.price * item.qty).toFixed(2) }}</td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>

          <!-- Totals -->
          <div class="flex justify-end pt-6 border-t border-slate-200 mt-4">
            <div class="w-full sm:w-64 space-y-2.5 text-sm">
              <div class="flex justify-between">
                <span class="text-slate-500">Subtotal</span>
                <span class="font-medium text-slate-900 tabular-nums">${{ Number(selectedOrder.itemsPrice || (selectedOrder.totalPrice - (selectedOrder.shippingPrice || 0))).toFixed(2) }}</span>
              </div>
              <div class="flex justify-between">
                <span class="text-slate-500">Shipping</span>
                <span class="font-medium text-slate-900 tabular-nums">${{ Number(selectedOrder.shippingPrice || 0).toFixed(2) }}</span>
              </div>
              <div class="flex justify-between items-baseline pt-3 border-t border-slate-200">
                <span class="font-semibold text-slate-900">Total</span>
                <span class="text-xl font-bold text-slate-900 tabular-nums">${{ Number(selectedOrder.totalPrice).toFixed(2) }}</span>
              </div>
            </div>
          </div>
          
          <div class="mt-12 pt-6 border-t border-slate-100 flex flex-col sm:flex-row items-center justify-between gap-2 text-xs text-slate-400">
            <p>Thank you for shopping with Next-Gen Streetwear.</p>
            <p>Questions? Contact support@nextgen.com</p>
          </div>

        </div>

        <!-- Footer Actions (Hidden on Print) -->
        <div class="bg-slate-50 border-t border-slate-200 px-6 py-3.5 flex items-center justify-end gap-2.5 print:hidden">
          <button
            @click="isReceiptModalOpen = false"
            class="px-4 py-2 rounded-lg border border-slate-200 bg-white text-slate-700 text-xs sm:text-sm font-semibold hover:bg-slate-100 transition-colors cursor-pointer"
          >
            Close
          </button>
          <button
            @click="printReceipt"
            class="inline-flex items-center gap-2 px-5 py-2 rounded-lg bg-slate-900 text-white text-xs sm:text-sm font-semibold hover:bg-slate-800 transition-colors cursor-pointer"
          >
            <Printer class="w-4 h-4" />
            <span>Print Invoice</span>
          </button>
        </div>

      </div>
    </div>

    <!-- ORDER TRACKING TIMELINE MODAL -->
    <div
      v-if="isTrackingModalOpen && selectedOrder"
      class="fixed inset-0 z-[110] flex items-center justify-center p-4 bg-black/60"
    >
      <div class="bg-white rounded-xl max-w-md w-full p-5 sm:p-8 shadow-xl border border-gray-200">
        
        <div class="flex items-start justify-between pb-4 sm:pb-6 border-b border-gray-200">
          <div>
            <h3 class="text-base sm:text-lg font-bold text-black">Track Order Delivery</h3>
            <p class="text-[10px] sm:text-xs text-gray-500 font-mono mt-0.5 sm:mt-1">#{{ selectedOrder._id.slice(-8).toUpperCase() }}</p>
          </div>
          <button
            @click="isTrackingModalOpen = false"
            class="p-1.5 sm:p-2 rounded-lg text-gray-400 hover:text-black hover:bg-gray-50 transition-colors"
          >
            <X class="w-4 h-4 sm:w-5 sm:h-5" />
          </button>
        </div>

        <!-- Stepper Timeline -->
        <div class="py-5 sm:py-8 space-y-4 sm:space-y-6">
          
          <!-- Step 1: Order Placed -->
          <div class="flex gap-3 sm:gap-4">
            <div class="flex flex-col items-center">
              <div class="w-6 h-6 sm:w-8 sm:h-8 rounded-full bg-indigo-600 text-white flex items-center justify-center text-xs font-bold shrink-0">
                <Check class="w-3 h-3 sm:w-4 sm:h-4" />
              </div>
              <div class="w-0.5 h-full bg-indigo-600 min-h-[24px] sm:min-h-[36px]"></div>
            </div>
            <div class="pb-2">
              <h4 class="text-xs sm:text-sm font-bold text-black">Order Placed</h4>
              <p class="text-[10px] sm:text-xs text-gray-500 mt-0.5 sm:mt-1">Order received and logged in system.</p>
              <p class="text-[9px] sm:text-[11px] text-gray-400 mt-0.5">{{ formatDate(selectedOrder.createdAt) }}</p>
            </div>
          </div>

          <!-- Step 2: Payment Verified -->
          <div class="flex gap-3 sm:gap-4">
            <div class="flex flex-col items-center">
              <div
                :class="[
                  'w-6 h-6 sm:w-8 sm:h-8 rounded-full flex items-center justify-center text-xs font-bold shrink-0 border-2',
                  selectedOrder.isPaid ? 'bg-indigo-600 border-indigo-600 text-white' : 'bg-white border-gray-300 text-gray-400'
                ]"
              >
                <Check v-if="selectedOrder.isPaid" class="w-3 h-3 sm:w-4 sm:h-4" />
                <Clock v-else class="w-3 h-3 sm:w-4 sm:h-4" />
              </div>
              <div
                :class="[
                  'w-0.5 h-full min-h-[24px] sm:min-h-[36px]',
                  selectedOrder.isPaid ? 'bg-indigo-600' : 'bg-gray-200'
                ]"
              ></div>
            </div>
            <div class="pb-2">
              <h4 class="text-xs sm:text-sm font-bold text-black">
                {{ selectedOrder.isPaid ? 'Payment Confirmed' : 'Payment Pending' }}
              </h4>
              <p class="text-[10px] sm:text-xs text-gray-500 mt-0.5 sm:mt-1">
                {{ selectedOrder.isPaid ? 'Transaction verified.' : 'Pending payment receipt.' }}
              </p>
            </div>
          </div>

          <!-- Step 3: Courier Dispatched -->
          <div class="flex gap-3 sm:gap-4">
            <div class="flex flex-col items-center">
              <div
                :class="[
                  'w-6 h-6 sm:w-8 sm:h-8 rounded-full border-2 flex items-center justify-center text-xs font-bold shrink-0',
                  (selectedOrder.isDispatched || selectedOrder.isDelivered)
                    ? 'bg-indigo-600 border-indigo-600 text-white'
                    : 'bg-white border-gray-300 text-gray-500'
                ]"
              >
                <Truck class="w-3 h-3 sm:w-4 sm:h-4" />
              </div>
              <div
                :class="[
                  'w-0.5 h-full min-h-[24px] sm:min-h-[36px]',
                  selectedOrder.isDelivered ? 'bg-indigo-600' : 'bg-gray-200'
                ]"
              ></div>
            </div>
            <div class="pb-2">
              <h4 class="text-xs sm:text-sm font-bold text-black">Dispatched via {{ selectedOrder.deliveryCompany || 'Courier' }}</h4>
              <p class="text-[10px] sm:text-xs text-gray-500 mt-0.5 sm:mt-1">Package handed over to delivery branch.</p>
              <p v-if="selectedOrder.dispatchedAt" class="text-[9px] sm:text-[11px] text-gray-400 mt-0.5">{{ formatDate(selectedOrder.dispatchedAt) }}</p>
            </div>
          </div>

          <!-- Step 4: Delivered -->
          <div class="flex gap-3 sm:gap-4">
            <div class="flex flex-col items-center">
              <div
                :class="[
                  'w-6 h-6 sm:w-8 sm:h-8 rounded-full flex items-center justify-center text-xs font-bold shrink-0 border-2',
                  selectedOrder.isDelivered ? 'bg-indigo-600 border-indigo-600 text-white' : 'bg-white border-gray-300 text-gray-400'
                ]"
              >
                <CheckCircle2 class="w-3 h-3 sm:w-4 sm:h-4" />
              </div>
            </div>
            <div>
              <h4 class="text-xs sm:text-sm font-bold text-black">
                {{ selectedOrder.isDelivered ? 'Successfully Delivered' : 'Out For Delivery' }}
              </h4>
              <p class="text-[10px] sm:text-xs text-gray-500 mt-0.5 sm:mt-1">
                {{ selectedOrder.isDelivered ? 'Package handed to recipient.' : 'Courier is en route.' }}
              </p>
            </div>
          </div>

        </div>

        <button
          @click="isTrackingModalOpen = false"
          class="w-full py-2.5 sm:py-3 rounded-lg bg-indigo-600 hover:bg-indigo-700 text-white text-xs sm:text-sm font-bold transition-colors"
        >
          Got It
        </button>

      </div>
    </div>

    <!-- Post-Delivery Rating & Report Issue Modal -->
    <div
      v-if="isPostDeliveryModalOpen && postDeliveryOrder"
      class="fixed inset-0 z-[110] bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4"
      @click.self="isPostDeliveryModalOpen = false"
    >
      <div class="bg-white rounded-2xl border border-slate-200 shadow-2xl w-full max-w-lg overflow-hidden">
        <!-- Header -->
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
          <div>
            <h3 class="text-base font-bold text-slate-900">Order Delivered!</h3>
            <p class="text-xs text-slate-500 mt-0.5 font-mono">#{{ postDeliveryOrder._id.slice(-8).toUpperCase() }}</p>
          </div>
          <button
            @click="isPostDeliveryModalOpen = false"
            class="w-8 h-8 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-500 flex items-center justify-center transition-colors"
          >
            <X class="w-4 h-4" />
          </button>
        </div>

        <!-- Tabs -->
        <div class="px-6 pt-4">
          <div class="grid grid-cols-2 gap-2 p-1 bg-slate-100 rounded-xl">
            <button
              @click="postDeliveryTab = 'rate'"
              :class="[
                'py-2 px-3 rounded-lg text-xs font-bold flex items-center justify-center gap-1.5 transition-all',
                postDeliveryTab === 'rate'
                  ? 'bg-white text-slate-900 shadow-sm'
                  : 'text-slate-500 hover:text-slate-700'
              ]"
            >
              <Star class="w-3.5 h-3.5 text-amber-500" />
              Rate Product
            </button>
            <button
              @click="postDeliveryTab = 'issue'"
              :class="[
                'py-2 px-3 rounded-lg text-xs font-bold flex items-center justify-center gap-1.5 transition-all',
                postDeliveryTab === 'issue'
                  ? 'bg-white text-slate-900 shadow-sm'
                  : 'text-slate-500 hover:text-slate-700'
              ]"
            >
              <MessageSquareWarning class="w-3.5 h-3.5 text-rose-500" />
              Report Problem
            </button>
          </div>
        </div>

        <!-- Body: Rate Product -->
        <div v-if="postDeliveryTab === 'rate'" class="p-6 space-y-4 max-h-[65vh] overflow-y-auto">
          <div
            v-for="entry in Object.values(itemRatings)"
            :key="entry.productId"
            class="p-4 rounded-xl border border-slate-200 bg-slate-50/60 space-y-3"
          >
            <div class="flex items-center gap-3">
              <img
                :src="entry.image || 'https://via.placeholder.com/80'"
                :alt="entry.name"
                class="w-12 h-12 rounded-lg object-cover border border-slate-200 shrink-0"
              />
              <div class="min-w-0 flex-1">
                <p class="text-sm font-bold text-slate-900 truncate">{{ entry.name }}</p>
                <div class="flex items-center gap-1 mt-1">
                  <button
                    v-for="star in 5"
                    :key="star"
                    type="button"
                    :disabled="entry.submitted"
                    @click="entry.rating = star"
                    class="p-0.5 transition-transform hover:scale-110 disabled:cursor-default"
                  >
                    <Star
                      class="w-5 h-5"
                      :class="star <= entry.rating ? 'text-amber-400 fill-amber-400' : 'text-slate-300'"
                    />
                  </button>
                  <span class="text-xs font-semibold text-slate-500 ml-1.5">{{ entry.rating }}/5</span>
                </div>
              </div>
              <span
                v-if="entry.submitted"
                class="text-[11px] font-bold px-2.5 py-1 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200 shrink-0"
              >
                {{ entry.error || 'Submitted' }}
              </span>
            </div>

            <textarea
              v-if="!entry.submitted"
              v-model="entry.comment"
              rows="2"
              placeholder="Share your thoughts on quality, fit, or delivery..."
              class="w-full px-3 py-2 rounded-lg border border-slate-200 bg-white text-xs text-slate-800 placeholder-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-500/20 focus:border-blue-500"
            ></textarea>
            <p v-if="entry.error && !entry.submitted" class="text-xs text-rose-600">{{ entry.error }}</p>
          </div>

          <div class="flex items-center justify-between gap-3 pt-2">
            <button
              @click="postDeliveryTab = 'issue'"
              type="button"
              class="text-xs font-semibold text-slate-500 hover:text-rose-600 transition-colors"
            >
              Have a problem? Contact Admin
            </button>
            <div class="flex items-center gap-2">
              <button
                @click="isPostDeliveryModalOpen = false"
                type="button"
                class="px-4 py-2 rounded-lg text-xs font-bold text-slate-600 bg-slate-100 hover:bg-slate-200 transition-colors"
              >
                Close
              </button>
              <button
                v-if="Object.values(itemRatings).some(r => !r.submitted)"
                @click="submitProductRatings"
                :disabled="submittingRatings"
                type="button"
                class="px-4 py-2 rounded-lg text-xs font-bold bg-indigo-600 hover:bg-indigo-700 text-white transition-colors disabled:opacity-50"
              >
                {{ submittingRatings ? 'Submitting...' : 'Submit Rating' }}
              </button>
            </div>
          </div>
        </div>

        <!-- Body: Report Product Problem to Admin -->
        <div v-else class="p-6 space-y-4">
          <div v-if="issueSent" class="p-4 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs space-y-1">
            <p class="font-bold">Message sent to Admin</p>
            <p>Our support team received your report and will reply to you shortly.</p>
          </div>

          <div class="space-y-1.5">
            <label class="block text-xs font-bold text-slate-700">Product</label>
            <select
              v-model="issueForm.productName"
              class="w-full px-3 py-2.5 rounded-lg border border-slate-200 bg-white text-xs text-slate-800 focus:outline-none focus:ring-2 focus:ring-blue-500/20 focus:border-blue-500"
            >
              <option v-for="(item, idx) in postDeliveryOrder.orderItems" :key="idx" :value="item.name">
                {{ item.name }}
              </option>
              <option value="Whole Order">Whole Order</option>
            </select>
          </div>

          <div class="space-y-1.5">
            <label class="block text-xs font-bold text-slate-700">Describe the problem</label>
            <textarea
              v-model="issueForm.message"
              rows="4"
              placeholder="e.g., Wrong size, damaged item, missing accessory..."
              class="w-full px-3 py-2.5 rounded-lg border border-slate-200 bg-white text-xs text-slate-800 placeholder-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-500/20 focus:border-blue-500"
            ></textarea>
          </div>

          <div class="flex items-center justify-end gap-2 pt-1">
            <button
              @click="isPostDeliveryModalOpen = false"
              type="button"
              class="px-4 py-2 rounded-lg text-xs font-bold text-slate-600 bg-slate-100 hover:bg-slate-200 transition-colors"
            >
              Close
            </button>
            <button
              @click="sendProductIssueToAdmin"
              :disabled="sendingIssue"
              type="button"
              class="px-4 py-2 rounded-lg text-xs font-bold bg-indigo-600 hover:bg-indigo-700 text-white transition-colors flex items-center gap-1.5 disabled:opacity-50"
            >
              <Send class="w-3.5 h-3.5" />
              {{ sendingIssue ? 'Sending...' : 'Send to Admin' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Google Authenticator 2FA Setup / Disable Modal -->
    <div
      v-if="show2FAModal"
      class="fixed inset-0 z-[100] bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4"
      @click.self="show2FAModal = false"
    >
      <div class="bg-white rounded-2xl border border-slate-200 shadow-2xl w-full max-w-md p-6 space-y-5">
        <div class="flex items-start justify-between gap-3">
          <div class="flex items-center gap-3">
            <div class="w-10 h-10 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center shrink-0">
              <QrCode class="w-5 h-5" />
            </div>
            <div>
              <h3 class="text-base font-bold text-slate-900">
                {{ twoFAMode === 'setup' ? 'Set up Google Authenticator' : 'Disable Two-Factor Auth' }}
              </h3>
              <p class="text-xs text-slate-500 mt-0.5">
                {{ twoFAMode === 'setup' ? 'Scan the QR code with Google Authenticator, then enter the 6-digit code.' : 'Enter your current 6-digit authenticator code to turn off 2FA.' }}
              </p>
            </div>
          </div>
          <button
            type="button"
            @click="show2FAModal = false"
            class="p-1.5 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-100 transition cursor-pointer"
          >
            <X class="w-4 h-4" />
          </button>
        </div>

        <template v-if="twoFAMode === 'setup'">
          <div v-if="twoFALoading && !twoFAQr" class="py-10 flex flex-col items-center justify-center gap-2 text-slate-400">
            <Loader2 class="w-6 h-6 animate-spin text-blue-600" />
            <span class="text-xs font-medium">Generating QR code...</span>
          </div>

          <div v-else class="space-y-4">
            <div class="flex justify-center">
              <div class="p-3 bg-white rounded-2xl border border-slate-200 shadow-xs">
                <img v-if="twoFAQr" :src="twoFAQr" alt="2FA QR Code" class="w-44 h-44 object-contain" />
              </div>
            </div>

            <div v-if="twoFASecret" class="bg-slate-50 border border-slate-200 rounded-xl p-3 flex items-center justify-between gap-2">
              <div class="min-w-0">
                <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">Manual Setup Key</p>
                <p class="text-xs font-mono font-bold text-slate-800 truncate mt-0.5">{{ twoFASecret }}</p>
              </div>
              <button
                type="button"
                @click="copy2FASecret"
                class="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 text-xs font-semibold text-slate-700 shrink-0 cursor-pointer"
              >
                <Copy class="w-3.5 h-3.5" />
                Copy
              </button>
            </div>
          </div>
        </template>

        <form @submit.prevent="twoFAMode === 'setup' ? verify2FASetup() : confirmDisable2FA()" class="space-y-4">
          <div>
            <label class="block text-xs font-semibold text-slate-700 mb-1.5">
              6-Digit Verification Code
            </label>
            <input
              v-model="twoFACode"
              type="text"
              inputmode="numeric"
              maxlength="6"
              placeholder="000000"
              class="w-full px-4 py-3 text-center text-lg font-mono font-bold tracking-[0.35em] text-slate-900 bg-slate-50 border border-slate-200 rounded-xl outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15"
            />
          </div>

          <div class="flex items-center gap-2.5">
            <button
              type="button"
              @click="show2FAModal = false"
              class="flex-1 py-2.5 rounded-xl border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-50 transition cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              :disabled="twoFALoading || twoFACode.replace(/\s+/g, '').length !== 6"
              :class="twoFAMode === 'setup' ? 'bg-indigo-600 hover:bg-indigo-700' : 'bg-rose-600 hover:bg-rose-700'"
              class="flex-1 py-2.5 rounded-xl text-xs font-semibold text-white transition disabled:opacity-50 cursor-pointer inline-flex items-center justify-center gap-1.5"
            >
              <Loader2 v-if="twoFALoading" class="w-3.5 h-3.5 animate-spin" />
              <span>{{ twoFAMode === 'setup' ? 'Verify & Enable' : 'Verify & Disable' }}</span>
            </button>
          </div>
        </form>
      </div>
    </div>

    <!-- SESSION DETAILS MODAL -->
    <div
      v-if="selectedSessionDetail"
      class="fixed inset-0 z-[110] flex items-center justify-center p-4 bg-slate-900/60 backdrop-blur-sm"
      @click.self="selectedSessionDetail = null"
    >
      <div class="bg-white rounded-2xl max-w-md w-full shadow-2xl border border-slate-200 overflow-hidden">
        <div class="px-5 py-4 border-b border-slate-100 flex items-center justify-between bg-slate-50/70">
          <div class="flex items-center gap-2.5">
            <Monitor v-if="selectedSessionDetail.deviceType === 'desktop'" class="w-4 h-4 text-indigo-600" />
            <Tablet v-else-if="selectedSessionDetail.deviceType === 'tablet'" class="w-4 h-4 text-indigo-600" />
            <Smartphone v-else class="w-4 h-4 text-indigo-600" />
            <h3 class="text-sm font-bold text-slate-900">Session Details</h3>
          </div>
          <button
            type="button"
            @click="selectedSessionDetail = null"
            class="p-1 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-200/60 transition cursor-pointer"
          >
            <X class="w-4 h-4" />
          </button>
        </div>

        <div class="p-5 space-y-3 text-xs">
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">Device</span>
            <span class="font-semibold text-slate-900 text-right">{{ selectedSessionDetail.deviceName }}</span>
          </div>
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">Operating System</span>
            <span class="font-semibold text-slate-900 text-right">{{ selectedSessionDetail.os }}</span>
          </div>
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">Browser / App</span>
            <span class="font-semibold text-slate-900 text-right">{{ selectedSessionDetail.browser }}</span>
          </div>
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">IP Address</span>
            <span class="font-mono font-semibold text-slate-900 text-right">{{ selectedSessionDetail.ipAddress }}</span>
          </div>
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">Login Method</span>
            <span class="font-semibold uppercase text-slate-900 text-right">{{ selectedSessionDetail.loginMethod || 'email' }}</span>
          </div>
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">Signed In</span>
            <span class="font-semibold text-slate-900 text-right">{{ formatDate(selectedSessionDetail.createdAt) }}</span>
          </div>
          <div class="flex justify-between gap-4 py-1.5 border-b border-slate-100">
            <span class="text-slate-500">Last Active</span>
            <span class="font-semibold text-slate-900 text-right">{{ formatDate(selectedSessionDetail.lastActiveAt) }}</span>
          </div>
          <div class="pt-1">
            <p class="text-slate-500 mb-1">User-Agent</p>
            <p class="p-2.5 rounded-lg bg-slate-50 border border-slate-200/80 font-mono text-[10.5px] text-slate-600 break-all">
              {{ selectedSessionDetail.userAgent || 'N/A' }}
            </p>
          </div>
        </div>

        <div class="px-5 py-3.5 bg-slate-50 border-t border-slate-100 flex items-center justify-end gap-2">
          <button
            v-if="!selectedSessionDetail.isCurrent"
            type="button"
            @click="terminateSingleSession(selectedSessionDetail)"
            :disabled="terminatingId === selectedSessionDetail._id"
            class="px-4 py-2 rounded-lg bg-rose-600 hover:bg-rose-700 text-white text-xs font-semibold transition cursor-pointer disabled:opacity-50"
          >
            {{ terminatingId === selectedSessionDetail._id ? 'Ending...' : 'Terminate Session' }}
          </button>
          <button
            type="button"
            @click="selectedSessionDetail = null"
            class="px-4 py-2 rounded-lg border border-slate-200 bg-white hover:bg-slate-100 text-slate-700 text-xs font-semibold transition cursor-pointer"
          >
            Close
          </button>
        </div>
      </div>
    </div>

  </div>
</template>



<style>
@media print {
  @page {
    size: letter portrait;
    margin: 0.5in;
  }
}
</style>

<style scoped>
.hide-scrollbar::-webkit-scrollbar {
  display: none;
}
.hide-scrollbar {
  -ms-overflow-style: none;
  scrollbar-width: none;
}
.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.2s ease, transform 0.2s ease;
}
.fade-enter-from,
.fade-leave-to {
  opacity: 0;
  transform: translateY(5px);
}
</style>