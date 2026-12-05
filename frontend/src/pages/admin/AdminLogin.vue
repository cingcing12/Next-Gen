<script setup>
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '../../stores/auth'
import { useUIStore } from '../../stores/ui'
import { ArrowLeft, Eye, EyeOff } from 'lucide-vue-next'

const router = useRouter()
const authStore = useAuthStore()
const ui = useUIStore()

const email = ref('')
const password = ref('')
const showPassword = ref(false)
const isLoading = ref(false)

const handleLogin = async () => {
  if (!email.value || !password.value) {
    ui.toast('Please enter your email and password.', 'error')
    return
  }

  try {
    isLoading.value = true
    await authStore.login(email.value, password.value)
    if (authStore.isAdmin) {
      ui.toast('Admin access granted.', 'success')
      router.push('/admin')
    } else {
      ui.toast('Access denied. You must be an administrator.', 'error')
      authStore.logout()
    }
  } catch (err) {
    ui.toast(err.response?.data?.message || 'Invalid email or password', 'error')
  } finally {
    isLoading.value = false
  }
}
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

      <!-- Admin Auth Card -->
      <div class="bg-white rounded-2xl border border-slate-200/90 shadow-sm p-6 sm:p-8">
        <div class="mb-6">
          <p class="text-[11px] font-semibold uppercase tracking-widest text-slate-400 mb-1.5">
            Admin Console
          </p>
          <h1 class="text-xl font-bold text-slate-900 tracking-tight">
            Admin sign in
          </h1>
          <p class="text-sm text-slate-500 mt-1">
            Sign in with your administrator credentials.
          </p>
        </div>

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
              placeholder="admin@next-gen.com"
              class="w-full px-3.5 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-slate-900 focus:ring-2 focus:ring-slate-900/10 transition-all"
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
                autocomplete="current-password"
                required
                placeholder="Enter your password"
                class="w-full pl-3.5 pr-10 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 bg-white border border-slate-200 rounded-lg outline-none focus:border-slate-900 focus:ring-2 focus:ring-slate-900/10 transition-all"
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

          <button
            type="submit"
            :disabled="isLoading"
            class="w-full flex items-center justify-center gap-2 py-2.5 px-4 bg-slate-900 hover:bg-slate-800 text-white rounded-lg text-sm font-semibold transition-colors active:scale-[0.99] disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer mt-2"
          >
            <template v-if="isLoading">
              <div class="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin"></div>
              <span>Signing in...</span>
            </template>
            <template v-else>
              <span>Sign in</span>
            </template>
          </button>
        </form>
      </div>

    </div>
  </div>
</template>
