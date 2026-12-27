<script setup>
import { ref, onMounted } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useUIStore } from '../stores/ui'
import { Eye, EyeOff, ArrowLeft, ShieldCheck } from 'lucide-vue-next'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()
const ui = useUIStore()

const GOOGLE_CLIENT_ID = '461901972919-ksel87duptinf6ojk8g1sdmtfm75ggdl.apps.googleusercontent.com'

const email = ref('')
const password = ref('')
const rememberMe = ref(true)
const showPassword = ref(false)
const isSubmitting = ref(false)

const requires2FA = ref(false)
const pendingUserId = ref('')
const twoFACode = ref('')

const handleLogin = async () => {
  if (!email.value || !password.value) {
    ui.toast('Please enter your email and password.', 'error')
    return
  }

  isSubmitting.value = true
  try {
    const res = await authStore.login(email.value, password.value)
    if (res?.twoFactorRequired && res?.userId) {
      pendingUserId.value = res.userId
      twoFACode.value = ''
      requires2FA.value = true
      ui.toast('Enter your 6-digit Google Authenticator code.', 'info')
      return
    }
    ui.toast('Welcome back! Successfully logged in.', 'success')
    if (authStore.isAdmin) {
      router.push('/admin')
    } else {
      router.push('/')
    }
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Invalid email or password', 'error')
  } finally {
    isSubmitting.value = false
  }
}

const handleVerify2FA = async () => {
  const code = twoFACode.value.replace(/\s+/g, '')
  if (!/^\d{6}$/.test(code)) {
    ui.toast('Please enter a valid 6-digit code.', 'error')
    return
  }

  isSubmitting.value = true
  try {
    await authStore.verify2FA(pendingUserId.value, code)
    ui.toast('Welcome back! Successfully logged in.', 'success')
    if (authStore.isAdmin) {
      router.push('/admin')
    } else {
      router.push('/')
    }
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Invalid 6-digit verification code', 'error')
  } finally {
    isSubmitting.value = false
  }
}

const handleGoogleCredential = async (response) => {
  try {
    const res = await authStore.loginWithGoogle(response.credential)
    if (res?.twoFactorRequired && res?.userId) {
      pendingUserId.value = res.userId
      twoFACode.value = ''
      requires2FA.value = true
      ui.toast('Enter your 6-digit Google Authenticator code.', 'info')
      return
    }
    ui.toast('Welcome back! Signed in with Google.', 'success')
    if (authStore.isAdmin) {
      router.push('/admin')
    } else {
      router.push('/')
    }
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Google sign-in failed', 'error')
  }
}

onMounted(() => {
  if (route.query.blocked === 'true') {
    ui.toast('Your account has been blocked by an administrator.', 'error')
  } else if (route.query.deleted === 'true') {
    ui.toast('Your account has been removed.', 'error')
  }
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
      const btnEl = document.getElementById('google-signin-btn')
      if (btnEl) {
        window.google.accounts.id.renderButton(
          btnEl,
          {
            theme: 'outline',
            size: 'large',
            width: 360,
            text: 'signin_with',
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
        <template v-if="requires2FA">
          <div class="mb-6 text-center">
            <div class="w-12 h-12 rounded-2xl bg-blue-50 text-blue-600 flex items-center justify-center mx-auto mb-3">
              <ShieldCheck class="w-6 h-6" />
            </div>
            <h1 class="text-xl font-bold text-slate-900 tracking-tight">
              Two-Factor Verification
            </h1>
            <p class="text-sm text-slate-500 mt-1">
              Enter the 6-digit code from your Google Authenticator app.
            </p>
          </div>

          <form @submit.prevent="handleVerify2FA" class="space-y-4">
            <div>
              <label for="twofa-code" class="block text-xs font-medium text-slate-700 mb-1.5">
                6-Digit Code
              </label>
              <input
                id="twofa-code"
                v-model="twoFACode"
                type="text"
                inputmode="numeric"
                maxlength="6"
                required
                placeholder="000000"
                class="w-full px-4 py-3 text-center text-lg font-mono font-bold tracking-[0.35em] text-slate-900 placeholder:text-slate-300 bg-slate-50 border border-slate-200 rounded-xl outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/15 transition-all"
              />
            </div>

            <button
              type="submit"
              :disabled="isSubmitting || twoFACode.replace(/\s+/g, '').length !== 6"
              class="w-full flex items-center justify-center gap-2 py-2.5 px-4 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-semibold shadow-sm shadow-indigo-600/20 transition-colors active:scale-[0.99] disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer"
            >
              <template v-if="isSubmitting">
                <div class="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin"></div>
                <span>Verifying...</span>
              </template>
              <template v-else>
                <span>Verify & Sign in</span>
              </template>
            </button>

            <button
              type="button"
              @click="requires2FA = false; twoFACode = ''"
              class="w-full py-2 text-xs font-semibold text-slate-500 hover:text-slate-900 transition cursor-pointer"
            >
              Back to Sign in
            </button>
          </form>
        </template>

        <template v-else>
          <div class="mb-6">
            <h1 class="text-xl font-bold text-slate-900 tracking-tight">
              Sign in
            </h1>
            <p class="text-sm text-slate-500 mt-1">
              Enter your account details to view orders and saved items.
            </p>
          </div>

        <!-- Google Sign-In -->
        <div class="mb-5">
          <div id="google-signin-btn" class="w-full flex justify-center"></div>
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
        <form class="space-y-4" @submit.prevent="handleLogin">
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
            <div class="flex items-center justify-between mb-1.5">
              <label for="password" class="block text-xs font-semibold text-slate-700">
                Password
              </label>
              <a href="#" class="text-xs font-medium text-slate-500 hover:text-slate-900 transition-colors">
                Forgot password?
              </a>
            </div>
            <div class="relative">
              <input
                id="password"
                v-model="password"
                :type="showPassword ? 'text' : 'password'"
                autocomplete="current-password"
                required
                placeholder="Enter your password"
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

          <div class="flex items-center">
            <input
              id="remember-me"
              v-model="rememberMe"
              type="checkbox"
              class="w-4 h-4 accent-blue-600 border-slate-300 rounded cursor-pointer"
            />
            <label for="remember-me" class="ml-2 block text-xs text-slate-600 cursor-pointer select-none">
              Keep me signed in on this device
            </label>
          </div>

          <button
            type="submit"
            :disabled="isSubmitting"
            class="w-full flex items-center justify-center gap-2 py-2.5 px-4 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-semibold shadow-sm shadow-indigo-600/20 transition-colors active:scale-[0.99] disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer"
          >
            <template v-if="isSubmitting">
              <div class="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin"></div>
              <span>Signing in...</span>
            </template>
            <template v-else>
              <span>Sign in</span>
            </template>
          </button>
        </form>

        <!-- Switch to Register -->
        <div class="mt-6 pt-5 border-t border-slate-100 text-center">
          <p class="text-xs text-slate-500">
            Don't have an account?
            <router-link to="/register" class="font-semibold text-slate-900 hover:underline ml-1">
              Create account
            </router-link>
          </p>
        </div>
        </template>
      </div>

    </div>
  </div>
</template>
