<script setup>
import { ref, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useUIStore } from '../stores/ui'
import { Eye, EyeOff, ArrowLeft } from 'lucide-vue-next'

const router = useRouter()
const authStore = useAuthStore()
const ui = useUIStore()

const GOOGLE_CLIENT_ID = '461901972919-ksel87duptinf6ojk8g1sdmtfm75ggdl.apps.googleusercontent.com'

const fullName = ref('')
const email = ref('')
const password = ref('')
const agreeTerms = ref(true)
const showPassword = ref(false)
const isSubmitting = ref(false)

const handleRegister = async () => {
  if (!fullName.value.trim() || !email.value.trim() || !password.value.trim()) {
    ui.toast('Please fill out all required fields.', 'error')
    return
  }

  if (password.value.length < 6) {
    ui.toast('Password must be at least 6 characters long.', 'error')
    return
  }

  if (!agreeTerms.value) {
    ui.toast('Please agree to the Terms of Service to continue.', 'error')
    return
  }

  isSubmitting.value = true
  try {
    await authStore.register(fullName.value, email.value, password.value)
    ui.toast('Account created successfully! Welcome.', 'success')
    router.push('/')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Registration failed', 'error')
  } finally {
    isSubmitting.value = false
  }
}

const handleGoogleCredential = async (response) => {
  try {
    await authStore.loginWithGoogle(response.credential)
    ui.toast('Account created with Google! Welcome.', 'success')
    router.push('/')
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Google sign-up failed', 'error')
  }
}

onMounted(() => {
  const script = document.createElement('script')
  script.src = 'https://accounts.google.com/gsi/client'
  script.async = true
  script.defer = true
  script.onload = () => {
    if (window.google?.accounts?.id) {
      window.google.accounts.id.initialize({
        client_id: GOOGLE_CLIENT_ID,
        callback: handleGoogleCredential,
      })
      const btnEl = document.getElementById('google-signup-btn')
      if (btnEl) {
        window.google.accounts.id.renderButton(
          btnEl,
          {
            theme: 'outline',
            size: 'large',
            width: 360,
            text: 'signup_with',
            shape: 'rectangular'
          }
        )
      }
    }
  }
  document.head.appendChild(script)
})
</script>

<template>
  <div class="min-h-screen bg-slate-50 flex flex-col justify-center py-10 px-4 sm:px-6">
    <div class="w-full max-w-[420px] mx-auto">

      <!-- Header Brand Logo (Matches MainLayout Header) -->
      <div class="flex items-center justify-between mb-6">
        <router-link to="/" class="inline-flex flex-col group focus:outline-none">
          <span class="text-xl font-black text-slate-900 tracking-tight leading-none uppercase" style="font-family: 'Montserrat', sans-serif;">
            Next-Gen
          </span>
          <span class="text-[10px] font-bold uppercase tracking-[0.2em] text-slate-400 mt-0.5" style="font-family: 'Syncopate', sans-serif;">
            Streetwear
          </span>
        </router-link>

        <router-link
          to="/"
          class="inline-flex items-center gap-1.5 text-xs font-medium text-slate-500 hover:text-slate-900 transition-colors"
        >
          <ArrowLeft class="w-3.5 h-3.5" />
          <span>Back to store</span>
        </router-link>
      </div>

      <!-- Auth Card -->
      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-sm p-6 sm:p-8">
        <div class="mb-6">
          <h1 class="text-xl font-bold text-slate-900 tracking-tight">
            Create account
          </h1>
          <p class="text-sm text-slate-500 mt-1">
            Sign up to track orders, save favorites, and checkout faster.
          </p>
        </div>

        <!-- Google Sign-Up -->
        <div class="mb-5">
          <div id="google-signup-btn" class="w-full flex justify-center"></div>
        </div>

        <!-- Divider -->
        <div class="relative my-5">
          <div class="absolute inset-0 flex items-center">
            <div class="w-full border-t border-slate-200"></div>
          </div>
          <div class="relative flex justify-center text-xs">
            <span class="bg-white px-3 text-slate-400 font-medium">or</span>
          </div>
        </div>

        <!-- Form -->
        <form class="space-y-4" @submit.prevent="handleRegister">
          <div>
            <label for="name" class="block text-xs font-semibold text-slate-700 mb-1.5">
              Full name
            </label>
            <input
              id="name"
              v-model="fullName"
              type="text"
              autocomplete="name"
              required
              placeholder="Your full name"
              class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15 transition-all"
            />
          </div>

          <div>
            <label for="email" class="block text-xs font-semibold text-slate-700 mb-1.5">
              Email
            </label>
            <input
              id="email"
              v-model="email"
              type="email"
              autocomplete="email"
              required
              placeholder="name@example.com"
              class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15 transition-all"
            />
          </div>

          <div>
            <label for="password" class="block text-xs font-semibold text-slate-700 mb-1.5">
              Password
            </label>
            <div class="relative">
              <input
                id="password"
                v-model="password"
                :type="showPassword ? 'text' : 'password'"
                autocomplete="new-password"
                required
                placeholder="At least 6 characters"
                class="w-full pl-3.5 pr-10 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15 transition-all"
              />
              <button
                type="button"
                @click="showPassword = !showPassword"
                class="absolute inset-y-0 right-0 pr-3 flex items-center text-slate-400 hover:text-slate-700 focus:outline-none cursor-pointer"
                :aria-label="showPassword ? 'Hide password' : 'Show password'"
              >
                <EyeOff v-if="showPassword" class="w-4 h-4" />
                <Eye v-else class="w-4 h-4" />
              </button>
            </div>
          </div>

          <div class="flex items-start pt-0.5">
            <input
              id="agree-terms"
              v-model="agreeTerms"
              type="checkbox"
              required
              class="w-4 h-4 mt-0.5 accent-blue-600 border-slate-300 rounded cursor-pointer"
            />
            <label for="agree-terms" class="ml-2 block text-xs text-slate-600 cursor-pointer leading-snug select-none">
              I agree to the <a href="#" class="text-slate-900 font-medium hover:underline">Terms of Service</a> and <a href="#" class="text-slate-900 font-medium hover:underline">Privacy Policy</a>
            </label>
          </div>

          <button
            type="submit"
            :disabled="isSubmitting"
            class="w-full flex items-center justify-center gap-2 py-2.5 px-4 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-semibold shadow-sm shadow-indigo-600/20 transition-colors active:scale-[0.99] disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer"
          >
            <template v-if="isSubmitting">
              <div class="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin"></div>
              <span>Creating account...</span>
            </template>
            <template v-else>
              <span>Create account</span>
            </template>
          </button>
        </form>

        <!-- Switch to Login -->
        <div class="mt-6 pt-5 border-t border-slate-100 text-center">
          <p class="text-xs text-slate-500">
            Already have an account?
            <router-link to="/login" class="font-semibold text-slate-900 hover:underline ml-1">
              Sign in
            </router-link>
          </p>
        </div>
      </div>

    </div>
  </div>
</template>
