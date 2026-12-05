<script setup>
import { useUIStore } from '../stores/ui'
import { CheckCircle2, AlertCircle, Info, X } from 'lucide-vue-next'

const ui = useUIStore()

const getIcon = (type) => {
  switch (type) {
    case 'success': return CheckCircle2
    case 'error': return AlertCircle
    default: return Info
  }
}

const getIconClass = (type) => {
  switch (type) {
    case 'success': return 'text-emerald-600'
    case 'error': return 'text-rose-600'
    default: return 'text-slate-600'
  }
}
</script>

<template>
  <div class="fixed bottom-4 right-4 left-4 sm:left-auto sm:top-5 sm:bottom-auto sm:right-5 z-[9999] flex flex-col gap-2.5 pointer-events-none items-center sm:items-end">
    <TransitionGroup
      enter-active-class="transition duration-250 ease-out"
      enter-from-class="translate-y-3 sm:translate-y-0 sm:translate-x-6 opacity-0"
      enter-to-class="translate-y-0 sm:translate-x-0 opacity-100"
      leave-active-class="transition duration-200 ease-in"
      leave-from-class="translate-y-0 sm:translate-x-0 opacity-100"
      leave-to-class="translate-y-3 sm:translate-y-0 sm:translate-x-6 opacity-0"
      move-class="transition duration-250 ease-out"
    >
      <div
        v-for="toast in ui.toasts"
        :key="toast.id"
        class="pointer-events-auto flex items-center gap-3 px-4 py-3 rounded-xl bg-white border border-slate-200 shadow-lg w-full max-w-[92vw] sm:min-w-[300px] sm:max-w-sm"
      >
        <component
          :is="getIcon(toast.type)"
          :class="['w-4 h-4 shrink-0', getIconClass(toast.type)]"
        />

        <p class="flex-1 text-xs sm:text-sm font-medium text-slate-800 leading-snug">
          {{ toast.message }}
        </p>

        <button
          type="button"
          @click="ui.removeToast(toast.id)"
          class="shrink-0 p-1 rounded-md text-slate-400 hover:text-slate-700 hover:bg-slate-100 transition-colors cursor-pointer"
          aria-label="Close notification"
        >
          <X class="w-3.5 h-3.5" />
        </button>
      </div>
    </TransitionGroup>
  </div>
</template>
