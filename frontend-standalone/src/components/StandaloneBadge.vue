<script setup>
import { ref, computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useUIStore } from '../stores/ui'
import { mockService } from '../mock/mockService'
import { 
  Sparkles, Shield, User, RotateCcw, ChevronDown, ChevronUp, 
  ExternalLink, CheckCircle, Database, LogOut
} from 'lucide-vue-next'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()
const ui = useUIStore()

const isOpen = ref(false)

const currentUser = computed(() => authStore.user)
const isAdmin = computed(() => authStore.isAdmin)
const isLoggedIn = computed(() => authStore.isAuthenticated)

const quickLoginAdmin = () => {
  const admin = mockService.login('admin@nextgen.com', 'admin123')
  authStore.setCredentials(admin)
  ui.toast('Logged in as Administrator (Admin Next-Gen)', 'success')
  if (!route.path.startsWith('/admin')) {
    router.push('/admin')
  }
}

const quickLoginUser = () => {
  const user = mockService.login('user@nextgen.com', 'user123')
  authStore.setCredentials(user)
  ui.toast('Logged in as Customer (Sokha Chan)', 'success')
  if (route.path.startsWith('/admin')) {
    router.push('/')
  }
}

const handleLogout = () => {
  authStore.logout()
  ui.toast('Logged out from demo session', 'info')
  router.push('/login')
}

const handleResetData = () => {
  if (confirm('Are you sure you want to reset all products, categories, orders, and users back to the original sample dataset?')) {
    mockService.resetToDemoData()
  }
}
</script>

<template>
  <div class="fixed bottom-4 right-4 z-50 font-sans text-xs">
    <!-- Collapsed Floating Button -->
    <button
      v-if="!isOpen"
      @click="isOpen = true"
      class="flex items-center gap-2 bg-gradient-to-r from-indigo-600 to-purple-600 text-white px-3.5 py-2.5 rounded-full shadow-xl shadow-indigo-500/25 hover:shadow-indigo-500/40 hover:scale-105 active:scale-95 transition-all cursor-pointer border border-white/20 backdrop-blur-md"
      title="Open Standalone Demo Controls"
    >
      <span class="relative flex h-2 w-2">
        <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-400 opacity-75"></span>
        <span class="relative inline-flex rounded-full h-2 w-2 bg-emerald-400"></span>
      </span>
      <Sparkles class="w-3.5 h-3.5 text-amber-300" />
      <span class="font-semibold tracking-wide">Standalone Mode</span>
    </button>

    <!-- Expanded Panel -->
    <div
      v-else
      class="w-80 sm:w-96 bg-white/95 backdrop-blur-xl rounded-2xl shadow-2xl border border-slate-200/80 p-4 transition-all animate-in fade-in slide-in-from-bottom-2 duration-200"
    >
      <!-- Panel Header -->
      <div class="flex items-start justify-between pb-3 border-b border-slate-100">
        <div class="flex items-center gap-2">
          <div class="w-7 h-7 rounded-lg bg-indigo-50 text-indigo-600 flex items-center justify-center font-bold">
            <Database class="w-4 h-4" />
          </div>
          <div>
            <h4 class="font-bold text-slate-800 text-sm flex items-center gap-1.5">
              Standalone Frontend
              <span class="px-1.5 py-0.5 text-[10px] font-semibold bg-emerald-50 text-emerald-600 border border-emerald-200/60 rounded">
                No DB / Backend
              </span>
            </h4>
            <p class="text-[11px] text-slate-500">100% Client-side with LocalStorage</p>
          </div>
        </div>
        <button
          @click="isOpen = false"
          class="text-slate-400 hover:text-slate-600 p-1 rounded-lg hover:bg-slate-100 transition-colors"
          title="Minimize"
        >
          <ChevronDown class="w-4 h-4" />
        </button>
      </div>

      <!-- Current Session Status -->
      <div class="my-3 p-2.5 bg-slate-50 rounded-xl border border-slate-100 flex items-center justify-between">
        <div class="flex items-center gap-2">
          <div :class="[
            'w-6 h-6 rounded-full flex items-center justify-center text-white text-[10px] font-bold',
            isAdmin ? 'bg-purple-600' : isLoggedIn ? 'bg-indigo-600' : 'bg-slate-400'
          ]">
            <Shield v-if="isAdmin" class="w-3 h-3" />
            <User v-else-if="isLoggedIn" class="w-3 h-3" />
            <span v-else>?</span>
          </div>
          <div>
            <div class="text-[11px] font-semibold text-slate-800">
              {{ isLoggedIn ? currentUser?.fullName : 'Guest Visitor' }}
            </div>
            <div class="text-[10px] text-slate-500">
              Role: <span class="capitalize font-medium">{{ currentUser?.role || 'Guest' }}</span>
            </div>
          </div>
        </div>
        <button
          v-if="isLoggedIn"
          @click="handleLogout"
          class="flex items-center gap-1 text-[11px] text-rose-500 hover:text-rose-600 hover:bg-rose-50 px-2 py-1 rounded-lg transition-colors"
        >
          <LogOut class="w-3 h-3" />
          Logout
        </button>
      </div>

      <!-- Quick Switchers -->
      <div class="space-y-1.5 mb-3">
        <div class="text-[10px] font-semibold uppercase tracking-wider text-slate-400 px-1">
          Quick Roles Switcher
        </div>
        <div class="grid grid-cols-2 gap-2">
          <button
            @click="quickLoginAdmin"
            :class="[
              'flex items-center justify-center gap-1.5 py-2 px-2.5 rounded-xl border font-medium transition-all text-[11px]',
              isAdmin 
                ? 'bg-purple-50 text-purple-700 border-purple-200 shadow-sm'
                : 'bg-white text-slate-700 border-slate-200 hover:bg-purple-50 hover:border-purple-200 hover:text-purple-700'
            ]"
          >
            <Shield class="w-3.5 h-3.5 text-purple-600" />
            <span>Admin View</span>
          </button>

          <button
            @click="quickLoginUser"
            :class="[
              'flex items-center justify-center gap-1.5 py-2 px-2.5 rounded-xl border font-medium transition-all text-[11px]',
              (isLoggedIn && !isAdmin)
                ? 'bg-indigo-50 text-indigo-700 border-indigo-200 shadow-sm'
                : 'bg-white text-slate-700 border-slate-200 hover:bg-indigo-50 hover:border-indigo-200 hover:text-indigo-700'
            ]"
          >
            <User class="w-3.5 h-3.5 text-indigo-600" />
            <span>Customer View</span>
          </button>
        </div>
      </div>

      <!-- Quick Navigation -->
      <div class="space-y-1.5 mb-3">
        <div class="text-[10px] font-semibold uppercase tracking-wider text-slate-400 px-1">
          Quick Navigation
        </div>
        <div class="grid grid-cols-3 gap-1.5 text-[11px]">
          <router-link
            to="/"
            class="text-center py-1.5 px-2 bg-slate-50 hover:bg-slate-100 rounded-lg text-slate-700 font-medium transition-colors"
          >
            Shop Home
          </router-link>
          <router-link
            to="/shop"
            class="text-center py-1.5 px-2 bg-slate-50 hover:bg-slate-100 rounded-lg text-slate-700 font-medium transition-colors"
          >
            All Products
          </router-link>
          <router-link
            to="/admin"
            class="text-center py-1.5 px-2 bg-slate-50 hover:bg-slate-100 rounded-lg text-slate-700 font-medium transition-colors"
          >
            Admin Panel
          </router-link>
        </div>
      </div>

      <!-- Reset Mock Database -->
      <div class="pt-2 border-t border-slate-100 flex items-center justify-between">
        <button
          @click="handleResetData"
          class="flex items-center gap-1 text-[11px] text-slate-500 hover:text-amber-600 hover:bg-amber-50 px-2 py-1 rounded-lg transition-colors cursor-pointer"
          title="Restore original sample data (products, orders, categories)"
        >
          <RotateCcw class="w-3 h-3" />
          <span>Reset Demo Data</span>
        </button>

        <span class="text-[10px] text-slate-400">
          Vite Port: 5174
        </span>
      </div>
    </div>
  </div>
</template>
