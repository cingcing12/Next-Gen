<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { useRouter } from 'vue-router'
import { ShieldCheck, MapPin, Check, Truck, Download } from 'lucide-vue-next'
import { useCartStore } from '../stores/cart'
import { useAuthStore } from '../stores/auth'
import { useUIStore } from '../stores/ui'
import { useShippingStore } from '../stores/shipping'
import { useSystemStore } from '../stores/system'
import api from '../api/axios'

const router = useRouter()
const cartStore = useCartStore()
const authStore = useAuthStore()
const ui = useUIStore()
const shippingStore = useShippingStore()
const systemStore = useSystemStore()

const freeShippingThreshold = computed(() => {
  const bannerText = systemStore.config?.announcementBanner || ''
  const match = bannerText.match(/\$(\d+(\.\d+)?)/)
  return match ? parseFloat(match[1]) : 100
})

const form = ref({
  fullName: authStore.user?.fullName || '',
  phone: authStore.user?.phone || '',
  address: authStore.user?.address || '',
  location: authStore.user?.location || '',
  telegramUsername: authStore.user?.telegramUsername || '',
  deliveryCompany: ''
})

// ── Load active shipping methods from backend ──────────────────────────────
const shippingLoading = ref(false)
const selectedMethod = ref(null)  // full method object

const loadShippingMethods = async () => {
  try {
    const methods = await shippingStore.fetchActiveMethods()
    if (methods && methods.length > 0) {
      if (selectedMethod.value) {
        const stillExists = methods.find(m => m._id === selectedMethod.value._id)
        if (stillExists) {
          selectShipping(stillExists)
        } else {
          selectShipping(methods[0])
        }
      } else {
        selectShipping(methods[0])
      }
    } else {
      selectedMethod.value = null
      form.value.deliveryCompany = ''
    }
  } catch {
    // fallback silently
  }
}

const handleShippingUpdated = async () => {
  await loadShippingMethods()
}

onMounted(async () => {
  window.addEventListener('system:shipping_updated', handleShippingUpdated)
  shippingLoading.value = true
  await loadShippingMethods()
  shippingLoading.value = false
})

const selectShipping = (method) => {
  selectedMethod.value = method
  form.value.deliveryCompany = method.name
}

const checkoutStep = ref(1)
const bakongQrImageUrl = ref(null)
const bakongMd5 = ref(null)
const currentOrderId = ref(null)
const finalPaidAmount = ref(0)
const orderPlaced = ref(false)
const confirmedSummary = ref(null)
const placingOrder = ref(false)
const orderError = ref('')

// Countdown timer
const countdown = ref(300) // 5 minutes in seconds
let countdownInterval = null
let pollInterval = null

const countdownFormatted = computed(() => {
  const m = Math.floor(countdown.value / 60).toString().padStart(2, '0')
  const s = (countdown.value % 60).toString().padStart(2, '0')
  return `${m}:${s}`
})

const shippingCost = computed(() => {
  if (cartStore.totalPrice >= freeShippingThreshold.value) {
    return 0
  }
  return selectedMethod.value?.price ?? 0
})
const orderTotal = computed(() => cartStore.totalPrice + shippingCost.value)

const displayItems = computed(() =>
  orderPlaced.value && confirmedSummary.value ? confirmedSummary.value.items : cartStore.items
)
const displaySubtotal = computed(() =>
  orderPlaced.value && confirmedSummary.value ? confirmedSummary.value.subtotal : cartStore.totalPrice
)
const displayShipping = computed(() =>
  orderPlaced.value && confirmedSummary.value ? confirmedSummary.value.shipping : shippingCost.value
)
const displayTotal = computed(() =>
  orderPlaced.value && confirmedSummary.value ? confirmedSummary.value.total : orderTotal.value
)

const clearTimers = () => {
  if (countdownInterval) clearInterval(countdownInterval)
  if (pollInterval) clearInterval(pollInterval)
  countdownInterval = null
  pollInterval = null
}

onUnmounted(() => {
  clearTimers()
  window.removeEventListener('system:shipping_updated', handleShippingUpdated)
})

// Step 1: Create the order in backend, then generate real Bakong QR
const proceedToPayment = async () => {
  if (!form.value.fullName || !form.value.phone || !form.value.address || !form.value.telegramUsername) {
    ui.toast('Please fill in all required fields.', 'error')
    return
  }

  placingOrder.value = true
  orderError.value = ''

  try {
    // 1. Create the pending order in database (or reuse existing if retry)
    let orderId = currentOrderId.value
    if (!orderId) {
      const orderData = {
        orderItems: cartStore.items.map(item => ({
          product: item.product?._id || item.product || item.id,
          name: item.name,
          image: item.image || 'https://via.placeholder.com/150',
          price: item.price,
          qty: item.qty,
          size: item.size || '',
          color: item.color || ''
        })),
        shippingAddress: {
          fullName: form.value.fullName,
          phone: form.value.phone,
          address: form.value.address,
          location: form.value.location || '',
          telegramUsername: form.value.telegramUsername,
          city: 'Phnom Penh',
          postalCode: '00000',
          country: 'Cambodia'
        },
        paymentMethod: 'bakong',
        deliveryCompany: form.value.deliveryCompany,
        itemsPrice: cartStore.totalPrice,
        taxPrice: 0,
        shippingPrice: shippingCost.value,
        totalPrice: orderTotal.value
      }

      const orderRes = await api.post('/orders', orderData)
      orderId = orderRes.data._id
      currentOrderId.value = orderId
    }

    // 2. Generate real Bakong KHQR using the order ID
    const bakongRes = await api.post('/bakong/generate', {
      orderId: orderId,
      amount: orderTotal.value
    })

    const { qrImage, md5 } = bakongRes.data
    bakongMd5.value = md5

    // Use the base64 QR image returned directly from backend
    bakongQrImageUrl.value = qrImage

    // 4. Go to QR step and start timers
    checkoutStep.value = 2
    startCountdown()
    startPolling()

  } catch (error) {
    orderError.value = error.response?.data?.message || 'Failed to initiate payment. Please try again.'
    ui.toast(orderError.value, 'error')
  } finally {
    placingOrder.value = false
  }
}

const startCountdown = () => {
  countdown.value = 300
  countdownInterval = setInterval(() => {
    countdown.value--
    if (countdown.value <= 0) {
      clearTimers()
      ui.toast('QR Code expired. Please try again.', 'error')
      checkoutStep.value = 1
    }
  }, 1000)
}

const startPolling = () => {
  pollInterval = setInterval(async () => {
    try {
      const res = await api.post('/bakong/check', {
        md5: bakongMd5.value,
        orderId: currentOrderId.value
      })
      if (res.data.success) {
        clearTimers()
        finalPaidAmount.value = orderTotal.value
        confirmedSummary.value = {
          items: cartStore.items.map(i => ({ ...i })),
          subtotal: cartStore.totalPrice,
          shipping: shippingCost.value,
          total: orderTotal.value,
        }
        cartStore.clearCart()
        orderPlaced.value = true
      }
      // success: false = not paid yet, keep polling silently
    } catch (err) {
      // network error — keep polling silently
    }
  }, 5000)
}

const cancelPayment = () => {
  clearTimers()
  checkoutStep.value = 1
  bakongQrImageUrl.value = null
}

const downloadingQr = ref(false)

const downloadQrCode = async () => {
  if (!bakongQrImageUrl.value || downloadingQr.value) return
  downloadingQr.value = true
  try {
    const qrImg = new Image()
    qrImg.crossOrigin = 'anonymous'
    await new Promise((resolve, reject) => {
      qrImg.onload = resolve
      qrImg.onerror = reject
      qrImg.src = bakongQrImageUrl.value
    })

    const w = 640
    const h = 840
    const canvas = document.createElement('canvas')
    canvas.width = w
    canvas.height = h
    const ctx = canvas.getContext('2d')

    // White background
    ctx.fillStyle = '#ffffff'
    ctx.fillRect(0, 0, w, h)

    // Bakong Red Header
    ctx.fillStyle = '#E12A27'
    ctx.fillRect(0, 0, w, 108)

    ctx.fillStyle = '#ffffff'
    ctx.font = '800 32px system-ui, -apple-system, sans-serif'
    ctx.textAlign = 'left'
    ctx.fillText('KHQR', 42, 66)

    ctx.font = '700 18px system-ui, -apple-system, sans-serif'
    ctx.textAlign = 'right'
    ctx.fillText('NEXT-GEN', w - 42, 64)

    // Merchant + Amount
    ctx.fillStyle = '#0f172a'
    ctx.textAlign = 'left'
    ctx.font = '700 22px system-ui, -apple-system, sans-serif'
    ctx.fillText('NEXT-GEN STREETWEAR', 42, 166)

    ctx.font = '800 36px system-ui, -apple-system, sans-serif'
    ctx.fillText(`$${orderTotal.value.toFixed(2)}`, 42, 214)

    // Dashed separator
    ctx.strokeStyle = '#e2e8f0'
    ctx.lineWidth = 2
    ctx.setLineDash([8, 8])
    ctx.beginPath()
    ctx.moveTo(42, 246)
    ctx.lineTo(w - 42, 246)
    ctx.stroke()
    ctx.setLineDash([])

    // QR Image
    const qrSize = 440
    const qrX = (w - qrSize) / 2
    const qrY = 286
    ctx.drawImage(qrImg, qrX, qrY, qrSize, qrSize)

    // Center NEXT-GEN STREETWEAR Logo Badge inside QR
    const badgeW = 114
    const badgeH = 42
    const bx = (w - badgeW) / 2
    const by = qrY + (qrSize - badgeH) / 2
    const r = 10

    ctx.fillStyle = '#ffffff'
    ctx.beginPath()
    ctx.roundRect(bx - 5, by - 5, badgeW + 10, badgeH + 10, r + 3)
    ctx.fill()

    ctx.strokeStyle = '#e2e8f0'
    ctx.lineWidth = 2
    ctx.stroke()

    ctx.fillStyle = '#0f172a'
    ctx.font = '900 17px Montserrat, system-ui, -apple-system, sans-serif'
    ctx.textAlign = 'center'
    ctx.textBaseline = 'middle'
    ctx.fillText('NEXT-GEN', w / 2, by + 16)

    ctx.fillStyle = '#94a3b8'
    ctx.font = '700 8px Syncopate, system-ui, -apple-system, sans-serif'
    ctx.fillText('S T R E E T W E A R', w / 2, by + 31)

    // Footer hint
    ctx.fillStyle = '#64748b'
    ctx.font = '500 18px system-ui, -apple-system, sans-serif'
    ctx.textBaseline = 'alphabetic'
    ctx.fillText('Scan with Bakong or any mobile banking app', w / 2, 785)

    const link = document.createElement('a')
    const shortId = (currentOrderId.value || Date.now().toString()).slice(-6).toUpperCase()
    link.download = `NextGen_KHQR_${shortId}.png`
    link.href = canvas.toDataURL('image/png')
    link.click()
    ui.toast('QR code downloaded!', 'success')
  } catch (err) {
    ui.toast('Failed to download QR code.', 'error')
  } finally {
    downloadingQr.value = false
  }
}
</script>

<template>
  <div class="bg-slate-50 min-h-screen py-12 pb-28 lg:pb-12 relative overflow-x-clip">
    <!-- Decorative background blobs -->
    <div class="absolute top-0 left-0 w-[500px] h-[500px] bg-indigo-200/40 rounded-full mix-blend-multiply filter blur-3xl opacity-70 animate-blob"></div>
    <div class="absolute top-0 right-0 w-[500px] h-[500px] bg-purple-200/40 rounded-full mix-blend-multiply filter blur-3xl opacity-70 animate-blob animation-delay-2000"></div>
    
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 relative z-10">
      <h1 class="text-2xl sm:text-4xl font-black text-slate-900 tracking-tight mb-6 sm:mb-10 text-center lg:text-left">Secure Checkout</h1>
      
      <div class="lg:grid lg:grid-cols-12 lg:gap-x-12 lg:items-start">
        <!-- Main Form / Payment Area -->
        <div class="lg:col-span-7 xl:col-span-8 relative">
          
          <transition name="slide-fade" mode="out-in">
            <!-- ══ ORDER SUCCESS CELEBRATION ══ -->
            <div v-if="orderPlaced" class="relative overflow-hidden">

              <!-- Confetti particles -->
              <div class="confetti-container pointer-events-none" aria-hidden="true">
                <span v-for="i in 30" :key="i" class="confetti-dot"
                  :style="{
                    '--x': `${Math.random() * 100}%`,
                    '--delay': `${Math.random() * 0.8}s`,
                    '--dur': `${0.8 + Math.random() * 1}s`,
                    '--color': ['#6366f1','#8b5cf6','#10b981','#f59e0b','#ec4899','#3b82f6'][i % 6],
                    '--rot': `${Math.random() * 720 - 360}deg`,
                    left: `${Math.random() * 100}%`,
                  }"
                ></span>
              </div>

              <!-- Main card -->
              <div class="bg-white/90 backdrop-blur-xl rounded-2xl sm:rounded-3xl shadow-2xl shadow-emerald-100/60 border border-white/80 p-5 sm:p-8 md:p-12 text-center relative z-10">

                <!-- Success ring + icon -->
                <div class="relative inline-flex items-center justify-center mb-6 sm:mb-8">
                  <!-- Outer pulse rings -->
                  <span class="absolute w-28 h-28 sm:w-40 sm:h-40 rounded-full bg-emerald-400/10 animate-ping-slow"></span>
                  <span class="absolute w-24 h-24 sm:w-32 sm:h-32 rounded-full bg-emerald-400/15 animate-ping-slow" style="animation-delay:0.3s"></span>
                  <!-- Rotating sparkle ring -->
                  <span class="absolute w-20 h-20 sm:w-28 sm:h-28 rounded-full border-[3px] sm:border-4 border-dashed border-emerald-300/60 animate-spin-slow"></span>
                  <!-- Main circle -->
                  <div class="w-16 h-16 sm:w-24 sm:h-24 rounded-full bg-gradient-to-tr from-emerald-400 to-teal-500 flex items-center justify-center shadow-xl shadow-emerald-500/40 animate-pop z-10">
                    <Check class="w-8 h-8 sm:w-12 sm:h-12 text-white stroke-[3]" />
                  </div>
                </div>

                <!-- Staggered text -->
                <div class="animate-rise" style="animation-delay:0.15s">
                  <div class="inline-flex items-center gap-1.5 sm:gap-2 px-3 sm:px-4 py-1 sm:py-1.5 rounded-full bg-emerald-50 border border-emerald-200 text-emerald-700 text-[10px] sm:text-xs font-bold uppercase tracking-wider mb-3 sm:mb-4">
                    <span class="w-1.5 h-1.5 sm:w-2 sm:h-2 rounded-full bg-emerald-500 animate-pulse"></span>
                    Payment Confirmed
                  </div>
                </div>

                <h2 class="text-2xl sm:text-4xl font-black text-slate-900 tracking-tight animate-rise" style="animation-delay:0.25s">Order Confirmed! 🎉</h2>

                <p class="text-xs sm:text-base text-slate-500 mt-2 sm:mt-3 mb-4 sm:mb-6 max-w-sm mx-auto leading-relaxed animate-rise" style="animation-delay:0.35s">
                  Thank you for shopping with <span class="font-bold text-indigo-600">Next-Gen</span>. Your order is confirmed and being prepared for delivery.
                </p>

                <!-- Order info strip -->
                <div class="animate-rise" style="animation-delay:0.45s">
                  <div class="grid grid-cols-3 gap-1.5 sm:gap-3 bg-slate-50 rounded-xl sm:rounded-2xl p-3 sm:p-5 mb-5 sm:mb-8 border border-slate-100">
                    <div class="text-center">
                      <p class="text-[8px] sm:text-[10px] font-bold uppercase tracking-wider text-slate-400 mb-0.5 sm:mb-1">Status</p>
                      <p class="text-[10px] sm:text-sm font-bold text-emerald-600 flex items-center justify-center gap-1">
                        <span class="w-1 h-1 sm:w-1.5 sm:h-1.5 rounded-full bg-emerald-500 inline-block"></span> Paid
                      </p>
                    </div>
                    <div class="text-center border-x border-slate-200">
                      <p class="text-[8px] sm:text-[10px] font-bold uppercase tracking-wider text-slate-400 mb-0.5 sm:mb-1">Delivery</p>
                      <p class="text-[10px] sm:text-sm font-bold text-slate-700 truncate px-1">{{ form.deliveryCompany || 'Standard' }}</p>
                    </div>
                    <div class="text-center">
                      <p class="text-[8px] sm:text-[10px] font-bold uppercase tracking-wider text-slate-400 mb-0.5 sm:mb-1">Total Paid</p>
                      <p class="text-[10px] sm:text-sm font-bold text-indigo-600">${{ finalPaidAmount.toFixed(2) }}</p>
                    </div>
                  </div>
                </div>

                <!-- Progress steps -->
                <div class="flex items-center justify-center gap-1 sm:gap-2 mb-6 sm:mb-8 animate-rise" style="animation-delay:0.55s">
                  <div v-for="(step, i) in ['Order Placed','Processing','Shipped','Delivered']" :key="i"
                    class="flex items-center gap-1 sm:gap-2">
                    <div class="flex flex-col items-center">
                      <div class="w-6 h-6 sm:w-8 sm:h-8 rounded-full flex items-center justify-center text-[10px] sm:text-xs font-black"
                        :class="i === 0 ? 'bg-emerald-500 text-white shadow-lg shadow-emerald-500/30' : 'bg-slate-100 text-slate-400'">
                        <Check v-if="i === 0" class="w-3 h-3 sm:w-4 sm:h-4" />
                        <span v-else>{{ i + 1 }}</span>
                      </div>
                      <p class="text-[8px] sm:text-[9px] font-bold text-center mt-1 whitespace-nowrap"
                        :class="i === 0 ? 'text-emerald-600' : 'text-slate-400'">{{ step }}</p>
                    </div>
                    <div v-if="i < 3" class="w-4 sm:w-10 h-0.5 mb-3 sm:mb-4"
                      :class="i === 0 ? 'bg-emerald-300' : 'bg-slate-200'"></div>
                  </div>
                </div>

                <!-- CTA Buttons -->
                <div class="flex flex-col sm:flex-row items-center justify-center gap-2 sm:gap-3 animate-rise" style="animation-delay:0.65s">
                  <button
                    @click="router.push('/profile')"
                    class="w-full sm:w-auto flex items-center justify-center gap-2 px-4 sm:px-6 py-2.5 sm:py-3.5 rounded-xl sm:rounded-2xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs sm:text-base font-bold transition-all hover:-translate-y-0.5"
                  >
                    View My Orders
                  </button>
                  <button
                    @click="router.push('/')"
                    class="w-full sm:w-auto flex items-center justify-center gap-2 px-6 sm:px-8 py-2.5 sm:py-3.5 rounded-xl sm:rounded-2xl bg-gradient-to-r from-indigo-600 to-indigo-700 hover:from-indigo-700 hover:to-indigo-800 text-white text-xs sm:text-base font-bold shadow-lg shadow-indigo-600/30 hover:shadow-indigo-600/50 hover:-translate-y-0.5 transition-all"
                  >
                    Continue Shopping →
                  </button>
                </div>

              </div>
            </div>

            <!-- Step 1: Information -->
            <div v-else-if="checkoutStep === 1" class="bg-white/80 backdrop-blur-xl rounded-2xl sm:rounded-3xl shadow-xl shadow-indigo-100/50 border border-white p-5 md:p-10">
              <div class="flex items-center gap-3 mb-5 sm:mb-8 pb-4 sm:pb-6 border-b border-slate-100">
                <div class="w-8 h-8 sm:w-10 sm:h-10 rounded-xl bg-indigo-50 flex items-center justify-center text-indigo-600 shrink-0">
                  <MapPin class="w-4 h-4 sm:w-5 sm:h-5" />
                </div>
                <h2 class="text-xl sm:text-2xl font-bold text-slate-900">Shipping Details</h2>
              </div>
              
              <form id="checkout-shipping-form" class="space-y-4 sm:space-y-7" @submit.prevent="proceedToPayment">
                <div class="grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-6">
                  <div class="relative group">
                    <label class="block text-[10px] sm:text-[11px] font-bold uppercase tracking-wider text-slate-500 mb-1.5 sm:mb-2">Full Name <span class="text-red-500">*</span></label>
                    <input v-model="form.fullName" type="text" required class="w-full rounded-xl sm:rounded-2xl bg-slate-50/50 border-slate-200 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 py-2.5 sm:py-3.5 px-3 sm:px-4 text-xs sm:text-base border transition-all duration-300 outline-none" placeholder="e.g. John Doe" />
                  </div>
                  <div class="relative group">
                    <label class="block text-[10px] sm:text-[11px] font-bold uppercase tracking-wider text-slate-500 mb-1.5 sm:mb-2">Phone Number <span class="text-red-500">*</span></label>
                    <input v-model="form.phone" type="tel" required class="w-full rounded-xl sm:rounded-2xl bg-slate-50/50 border-slate-200 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 py-2.5 sm:py-3.5 px-3 sm:px-4 text-xs sm:text-base border transition-all duration-300 outline-none" placeholder="e.g. 012 345 678" />
                  </div>
                </div>

                <div class="relative group">
                  <label class="block text-[10px] sm:text-[11px] font-bold uppercase tracking-wider text-slate-500 mb-1.5 sm:mb-2">Telegram Username <span class="text-red-500">*</span></label>
                  <div class="relative flex items-center">
                    <span class="absolute left-3 sm:left-4 text-slate-400 font-bold text-xs sm:text-base">@</span>
                    <input v-model="form.telegramUsername" type="text" required class="w-full pl-8 sm:pl-10 rounded-xl sm:rounded-2xl bg-slate-50/50 border-slate-200 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 py-2.5 sm:py-3.5 pr-3 sm:pr-4 text-xs sm:text-base border transition-all duration-300 outline-none" placeholder="username" />
                  </div>
                </div>

                <div class="relative group">
                  <label class="block text-[10px] sm:text-[11px] font-bold uppercase tracking-wider text-slate-500 mb-1.5 sm:mb-2">Full Address <span class="text-red-500">*</span></label>
                  <textarea v-model="form.address" rows="3" required class="w-full rounded-xl sm:rounded-2xl bg-slate-50/50 border-slate-200 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 py-2.5 sm:py-3.5 px-3 sm:px-4 text-xs sm:text-base border transition-all duration-300 outline-none resize-none" placeholder="House #, Street, Sangkat, Khan, City..."></textarea>
                </div>
                
                <div class="relative group">
                  <label class="block text-[10px] sm:text-[11px] font-bold uppercase tracking-wider text-slate-500 mb-1.5 sm:mb-2">Location (Optional Link)</label>
                  <input v-model="form.location" type="text" class="w-full rounded-xl sm:rounded-2xl bg-slate-50/50 border-slate-200 focus:bg-white focus:border-indigo-500 focus:ring-4 focus:ring-indigo-500/10 py-2.5 sm:py-3.5 px-3 sm:px-4 text-xs sm:text-base border transition-all duration-300 outline-none" placeholder="Google Maps link" />
                </div>

                <div class="pt-4 sm:pt-6">
                  <h3 class="text-[10px] sm:text-[11px] font-bold uppercase tracking-wider text-slate-500 mb-3 sm:mb-4 flex items-center gap-2">
                    <Truck class="w-3.5 h-3.5 sm:w-4 sm:h-4" /> Delivery Method
                  </h3>

                  <!-- Loading skeleton -->
                  <div v-if="shippingLoading" class="grid grid-cols-1 md:grid-cols-2 gap-3 sm:gap-4">
                    <div v-for="i in 2" :key="i" class="h-20 rounded-xl sm:rounded-2xl bg-slate-100 animate-pulse"></div>
                  </div>

                  <!-- No methods configured -->
                  <div v-else-if="shippingStore.methods.length === 0" class="p-3 sm:p-4 rounded-xl sm:rounded-2xl border border-amber-200 bg-amber-50 text-amber-700 text-xs sm:text-sm font-medium">
                    ⚠️ No delivery methods configured. Please contact the store.
                  </div>

                  <!-- Dynamic method cards -->
                  <div v-else class="grid grid-cols-1 md:grid-cols-2 gap-3 sm:gap-4">
                    <label
                      v-for="method in shippingStore.methods"
                      :key="method._id"
                      @click="selectShipping(method)"
                      :class="[
                        'relative flex flex-col p-4 sm:p-5 border-2 rounded-xl sm:rounded-2xl cursor-pointer transition-all duration-300 transform',
                        selectedMethod?._id === method._id
                          ? 'border-indigo-600 bg-indigo-50/80 shadow-md scale-[1.02]'
                          : 'border-slate-200 hover:border-slate-300 hover:bg-slate-50 hover:scale-[1.01]'
                      ]"
                    >
                      <input type="radio" :value="method._id" class="sr-only" />
                      <span class="flex items-center justify-between">
                        <span class="font-bold text-slate-900 flex items-center gap-2 text-sm sm:text-base">
                          <span class="text-lg sm:text-xl">{{ method.icon || '🚚' }}</span>
                          {{ method.name }}
                        </span>
                        <div :class="['w-5 h-5 sm:w-6 sm:h-6 rounded-full flex items-center justify-center transition-colors', selectedMethod?._id === method._id ? 'bg-indigo-600' : 'bg-slate-200']">
                          <Check v-if="selectedMethod?._id === method._id" class="w-3 h-3 sm:w-4 sm:h-4 text-white" />
                        </div>
                      </span>
                      <span class="mt-1.5 sm:mt-2 text-[10px] sm:text-xs text-slate-500 font-medium">
                        {{ method.description || 'Standard delivery' }} ·
                        <span class="text-indigo-600 font-bold">+${{ Number(method.price).toFixed(2) }}</span>
                        <span v-if="method.estimatedDays" class="text-slate-400 ml-1">({{ method.estimatedDays }})</span>
                      </span>
                    </label>
                  </div>
                </div>

                <p v-if="orderError" class="mt-2 text-xs sm:text-sm font-bold text-red-500 text-center bg-red-50 py-2 rounded-lg">{{ orderError }}</p>
              </form>
            </div>

            <!-- Step 2: Bakong KHQR Payment -->
            <div v-else class="bg-white rounded-2xl sm:rounded-3xl shadow-sm border border-slate-200/90 p-6 sm:p-8 md:p-10 text-center">
              <div class="inline-flex items-center justify-center w-10 h-10 bg-blue-50 text-blue-600 rounded-xl mb-4">
                <ShieldCheck class="w-5 h-5" />
              </div>
              <h2 class="text-xl sm:text-2xl font-bold text-slate-900 mb-1.5 tracking-tight">Secure Payment</h2>
              <p class="text-xs sm:text-sm text-slate-500 mb-6 max-w-sm mx-auto leading-relaxed">
                Scan the KHQR code below using Bakong or any supported mobile banking app.
              </p>

              <!-- Clean KHQR Card -->
              <div class="max-w-[290px] sm:max-w-[310px] mx-auto rounded-2xl border border-slate-200 bg-white shadow-md overflow-hidden mb-5">
                <div class="bg-[#E12A27] px-5 py-3 flex items-center justify-between text-white">
                  <span class="text-sm font-black tracking-wider">KHQR</span>
                  <span class="text-[11px] font-bold tracking-widest uppercase opacity-90">Next-Gen</span>
                </div>

                <div class="px-5 pt-4 pb-3 text-left border-b border-dashed border-slate-200">
                  <p class="text-[11px] font-bold uppercase tracking-wider text-slate-400">Next-Gen Streetwear</p>
                  <p class="text-2xl font-black text-slate-900 mt-0.5 tabular-nums">${{ orderTotal.toFixed(2) }}</p>
                </div>

                <div class="p-5 flex items-center justify-center bg-white">
                  <div class="relative w-52 h-52 sm:w-56 sm:h-56">
                    <img :src="bakongQrImageUrl" alt="Bakong KHQR" class="w-full h-full object-contain" />
                    <!-- Center NEXT-GEN STREETWEAR Logo Badge -->
                    <div class="absolute inset-0 flex items-center justify-center pointer-events-none">
                      <div class="px-2.5 py-1.5 rounded-lg bg-white border border-slate-200 shadow-md flex flex-col items-center justify-center">
                        <span class="text-[10px] font-black text-slate-900 tracking-tight leading-none uppercase" style="font-family: 'Montserrat', sans-serif;">
                          NEXT-GEN
                        </span>
                        <span class="text-[5px] font-bold uppercase tracking-[0.22em] text-slate-400 mt-0.5 leading-none" style="font-family: 'Syncopate', sans-serif;">
                          STREETWEAR
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
              </div>

              <div class="max-w-[290px] sm:max-w-[310px] mx-auto space-y-3">
                <button
                  type="button"
                  @click="downloadQrCode"
                  :disabled="downloadingQr"
                  class="w-full inline-flex items-center justify-center gap-2 py-2.5 px-4 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-xs sm:text-sm font-semibold shadow-sm shadow-indigo-600/20 transition cursor-pointer disabled:opacity-60"
                >
                  <Download class="w-4 h-4" />
                  <span>{{ downloadingQr ? 'Downloading...' : 'Download QR Code' }}</span>
                </button>

                <div class="inline-flex items-center justify-center gap-2 px-3.5 py-1.5 bg-rose-50 rounded-full border border-rose-100">
                  <span class="w-2 h-2 rounded-full bg-rose-500 animate-pulse"></span>
                  <p class="text-[11px] sm:text-xs font-semibold text-rose-600">
                    Awaiting payment · <span class="font-mono font-bold" :class="countdown < 60 ? 'text-red-600' : ''">{{ countdownFormatted }}</span>
                  </p>
                </div>
              </div>

              <div class="mt-6">
                <button @click="cancelPayment" class="text-xs font-semibold text-slate-400 hover:text-slate-800 transition-colors cursor-pointer">
                  Cancel &amp; Edit Details
                </button>
              </div>
            </div>
          </transition>

        </div>

        <!-- Order Summary Sidebar -->
        <div class="lg:col-span-5 xl:col-span-4 mt-6 sm:mt-10 lg:mt-0 lg:sticky lg:top-24">
          <div class="bg-slate-900 rounded-3xl shadow-2xl shadow-slate-900/40 p-5 md:p-8 text-white overflow-hidden relative">
            
            <!-- Sidebar decorations -->
            <div class="absolute top-0 right-0 w-32 h-32 bg-indigo-500 rounded-full mix-blend-screen filter blur-3xl opacity-30 transform translate-x-10 -translate-y-10"></div>
            
            <h2 class="text-lg sm:text-xl font-black mb-5 sm:mb-8 flex items-center gap-2 relative z-10">
              Order Summary
              <span class="px-2 py-0.5 bg-white/10 rounded-md text-[10px] sm:text-xs font-bold">{{ displayItems.length }}</span>
            </h2>
            
            <div class="space-y-3 sm:space-y-4 mb-6 sm:mb-8 relative z-10 max-h-[40vh] overflow-y-auto pr-2 custom-scrollbar">
              <transition-group name="list" appear>
                <div v-for="(item, index) in displayItems" :key="`${item.product}-${item.color}-${item.size}-${index}`" class="flex gap-3 sm:gap-4 p-2.5 sm:p-3 rounded-2xl hover:bg-white/5 transition-colors" :style="`transition-delay: ${index * 50}ms`">
                  <div class="w-14 h-14 sm:w-16 sm:h-16 bg-white/10 rounded-xl overflow-hidden flex-shrink-0 border border-white/5">
                    <img :src="item.image" :alt="item.name" class="w-full h-full object-cover" />
                  </div>
                  <div class="flex-grow flex flex-col justify-center">
                    <h4 class="text-xs sm:text-sm font-bold text-white line-clamp-1 mb-0.5 sm:mb-1">{{ item.name }}</h4>
                    <div class="flex items-center gap-1.5 sm:gap-2 text-[10px] sm:text-xs text-slate-400 font-medium">
                      <span>Qty: {{ item.qty }}</span>
                      <span v-if="item.size || (item.color && item.color.toLowerCase() !== 'default')">•</span>
                      <span v-if="item.size || (item.color && item.color.toLowerCase() !== 'default')" class="uppercase">
                        <template v-if="item.color && item.color.toLowerCase() !== 'default'">{{ item.color }} </template>
                        {{ item.size }}
                      </span>
                    </div>
                  </div>
                  <div class="flex flex-col items-end justify-center">
                    <p class="text-xs sm:text-sm font-bold">${{ (item.price * item.qty).toFixed(2) }}</p>
                    <p v-if="item.qty > 1" class="text-[9px] sm:text-[10px] text-slate-400 font-medium">${{ item.price.toFixed(2) }} each</p>
                  </div>
                </div>
              </transition-group>
            </div>

            <!-- Receipt cut line -->
            <div class="relative flex items-center justify-center my-4 sm:my-6 z-10">
              <div class="absolute left-0 w-3 h-3 sm:w-4 sm:h-4 bg-slate-50 rounded-full -translate-x-10"></div>
              <div class="w-full border-t-2 border-dashed border-white/20"></div>
              <div class="absolute right-0 w-3 h-3 sm:w-4 sm:h-4 bg-slate-50 rounded-full translate-x-10"></div>
            </div>

            <div class="space-y-3 sm:space-y-4 relative z-10">
              <div class="flex justify-between text-xs sm:text-sm text-slate-300 font-medium">
                <span>Subtotal</span>
                <span class="text-white">${{ displaySubtotal.toFixed(2) }}</span>
              </div>
              <div class="flex justify-between text-xs sm:text-sm text-slate-300 font-medium">
                <span>Shipping <span v-if="form.deliveryCompany" class="text-[9px] sm:text-[10px] bg-white/10 px-1.5 py-0.5 rounded ml-1">{{ form.deliveryCompany.split(' ')[0] }}</span></span>
                <span class="text-white">
                  <template v-if="displayShipping === 0 && selectedMethod?.price > 0">
                    <span class="line-through text-slate-500 mr-2">${{ selectedMethod.price.toFixed(2) }}</span>
                    <span class="text-emerald-400 font-bold">FREE</span>
                  </template>
                  <template v-else>
                    ${{ displayShipping.toFixed(2) }}
                  </template>
                </span>
              </div>
              
              <div class="flex justify-between items-end pt-4 sm:pt-6 border-t border-white/10">
                <span class="text-sm sm:text-base font-medium text-slate-300">{{ orderPlaced ? 'Total Paid' : 'Total Due' }}</span>
                <span class="text-2xl sm:text-3xl font-black text-white">${{ displayTotal.toFixed(2) }}</span>
              </div>

              <button
                v-if="checkoutStep === 1 && !orderPlaced"
                type="submit"
                form="checkout-shipping-form"
                :disabled="placingOrder"
                class="hidden lg:flex w-full mt-2 py-3.5 px-5 rounded-xl bg-indigo-600 hover:bg-indigo-500 text-white font-bold text-sm shadow-lg shadow-indigo-600/30 transition-all items-center justify-center gap-2 disabled:opacity-60 disabled:cursor-not-allowed cursor-pointer"
              >
                <svg v-if="placingOrder" class="animate-spin h-4 w-4 text-white" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
                  <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                  <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
                </svg>
                <span>{{ placingOrder ? 'Generating Payment...' : 'Proceed to Payment' }}</span>
              </button>
            </div>
            
          </div>
        </div>
      </div>
    </div>

    <!-- Fixed Mobile Bottom Checkout Bar -->
    <div
      v-if="checkoutStep === 1 && !orderPlaced"
      class="lg:hidden fixed bottom-0 inset-x-0 z-40 bg-white/95 backdrop-blur-md border-t border-slate-200 px-4 py-3 shadow-[0_-8px_24px_rgba(15,23,42,0.08)]"
    >
      <div class="max-w-7xl mx-auto flex items-center justify-between gap-3">
        <div>
          <p class="text-[10px] font-semibold uppercase tracking-wider text-slate-400">Total Due</p>
          <p class="text-lg font-black text-slate-900 leading-tight">${{ orderTotal.toFixed(2) }}</p>
        </div>
        <button
          type="submit"
          form="checkout-shipping-form"
          :disabled="placingOrder"
          class="flex-1 max-w-[240px] py-3 px-4 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-sm shadow-md shadow-indigo-600/25 transition-all flex items-center justify-center gap-2 disabled:opacity-60 disabled:cursor-not-allowed cursor-pointer"
        >
          <svg v-if="placingOrder" class="animate-spin h-4 w-4 text-white" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
            <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
            <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
          </svg>
          <span>{{ placingOrder ? 'Generating...' : 'Proceed to Payment' }}</span>
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
/* Animations & Transitions */
.slide-fade-enter-active {
  transition: all 0.5s cubic-bezier(0.4, 0, 0.2, 1);
}
.slide-fade-leave-active {
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}
.slide-fade-enter-from {
  opacity: 0;
  transform: translateY(20px) scale(0.98);
}
.slide-fade-leave-to {
  opacity: 0;
  transform: translateY(-20px) scale(0.98);
}

.list-enter-active,
.list-leave-active {
  transition: all 0.5s ease;
}
.list-enter-from,
.list-leave-to {
  opacity: 0;
  transform: translateX(30px);
}

@keyframes blob {
  0% { transform: translate(0px, 0px) scale(1); }
  33% { transform: translate(30px, -50px) scale(1.1); }
  66% { transform: translate(-20px, 20px) scale(0.9); }
  100% { transform: translate(0px, 0px) scale(1); }
}
.animate-blob {
  animation: blob 7s infinite;
}
.animation-delay-2000 {
  animation-delay: 2s;
}

@keyframes bounce-in {
  0% { transform: scale(0); opacity: 0; }
  50% { transform: scale(1.1); opacity: 1; }
  100% { transform: scale(1); opacity: 1; }
}
.animate-bounce-in { animation: bounce-in 0.6s cubic-bezier(0.2, 0.8, 0.2, 1) forwards; }

/* ── Success celebration ─────────────────────────────────────────── */
@keyframes pop {
  0%   { transform: scale(0) rotate(-15deg); opacity: 0; }
  60%  { transform: scale(1.15) rotate(5deg); opacity: 1; }
  80%  { transform: scale(0.95) rotate(-2deg); }
  100% { transform: scale(1) rotate(0deg); opacity: 1; }
}
.animate-pop { animation: pop 0.65s cubic-bezier(0.34, 1.56, 0.64, 1) forwards; }

@keyframes rise {
  0%   { opacity: 0; transform: translateY(22px); }
  100% { opacity: 1; transform: translateY(0); }
}
.animate-rise { animation: rise 0.55s ease forwards; opacity: 0; }

@keyframes ping-slow {
  0%, 100% { transform: scale(1); opacity: 0.4; }
  50%       { transform: scale(1.15); opacity: 0; }
}
.animate-ping-slow { animation: ping-slow 2s ease-in-out infinite; }

@keyframes spin-slow {
  from { transform: rotate(0deg); }
  to   { transform: rotate(360deg); }
}
.animate-spin-slow { animation: spin-slow 8s linear infinite; }

/* ── Confetti ─────────────────────────────────────────────────────── */
.confetti-container {
  position: absolute; inset: 0;
  overflow: hidden; z-index: 20;
}
.confetti-dot {
  position: absolute;
  top: -10px;
  width: 10px; height: 10px;
  border-radius: 50%;
  background-color: var(--color);
  animation: confetti-fall var(--dur) var(--delay) ease-out forwards;
  opacity: 0;
}
@keyframes confetti-fall {
  0%   { opacity: 1; transform: translateY(0) rotate(0deg) scale(1); }
  100% { opacity: 0; transform: translateY(420px) rotate(var(--rot)) scale(0.5); }
}

@keyframes fade-in-up {
  0% { opacity: 0; transform: translateY(20px); }
  100% { opacity: 1; transform: translateY(0); }
}
.animate-fade-in-up {
  animation: fade-in-up 0.6s ease-out forwards;
}

.custom-scrollbar::-webkit-scrollbar {
  width: 4px;
}
.custom-scrollbar::-webkit-scrollbar-track {
  background: rgba(255, 255, 255, 0.05);
  border-radius: 10px;
}
.custom-scrollbar::-webkit-scrollbar-thumb {
  background: rgba(255, 255, 255, 0.2);
  border-radius: 10px;
}
.custom-scrollbar::-webkit-scrollbar-thumb:hover {
  background: rgba(255, 255, 255, 0.3);
}
</style>
