<script setup>
import { computed } from 'vue'
import { useUIStore } from '../stores/ui'
import { AlertTriangle, HelpCircle } from 'lucide-vue-next'
import { useScrollLock } from '../composables/useScrollLock'

const ui = useUIStore()

useScrollLock(computed(() => ui.confirmDialog.isOpen))

const handleConfirm = () => {
  ui.resolveConfirm(true)
}

const handleCancel = () => {
  ui.resolveConfirm(false)
}

const isDanger = () => ui.confirmDialog.type === 'danger'
</script>

<template>
  <Transition
    enter-active-class="transition duration-200 ease-out"
    enter-from-class="opacity-0"
    enter-to-class="opacity-100"
    leave-active-class="transition duration-150 ease-in"
    leave-from-class="opacity-100"
    leave-to-class="opacity-0"
  >
    <div v-if="ui.confirmDialog.isOpen" class="fixed inset-0 z-[9999] flex items-center justify-center p-4">
      <!-- Backdrop -->
      <div
        class="absolute inset-0 bg-slate-900/45 backdrop-blur-[2px]"
        @click="handleCancel"
        @touchmove.prevent
        @wheel.prevent
      ></div>

      <!-- Dialog -->
      <Transition
        enter-active-class="transition duration-200 ease-out"
        enter-from-class="opacity-0 scale-95 translate-y-2"
        enter-to-class="opacity-100 scale-100 translate-y-0"
        leave-active-class="transition duration-150 ease-in"
        leave-from-class="opacity-100 scale-100 translate-y-0"
        leave-to-class="opacity-0 scale-95 translate-y-2"
      >
        <div
          v-if="ui.confirmDialog.isOpen"
          class="relative bg-white rounded-xl border border-slate-200 shadow-xl p-6 max-w-sm w-full"
        >
          <div class="flex items-start gap-3.5">
            <div
              :class="[
                'w-10 h-10 rounded-lg flex items-center justify-center shrink-0',
                isDanger() ? 'bg-rose-50 text-rose-600' : 'bg-slate-100 text-slate-700'
              ]"
            >
              <component :is="isDanger() ? AlertTriangle : HelpCircle" class="w-5 h-5" />
            </div>

            <div class="min-w-0 flex-1 pt-0.5">
              <h3 class="text-base font-semibold text-slate-900 leading-snug">
                {{ ui.confirmDialog.title }}
              </h3>
              <p v-if="ui.confirmDialog.message" class="text-sm text-slate-500 mt-1 leading-relaxed">
                {{ ui.confirmDialog.message }}
              </p>
            </div>
          </div>

          <div class="flex items-center justify-end gap-2.5 mt-6">
            <button
              type="button"
              @click="handleCancel"
              class="px-4 py-2 bg-white hover:bg-slate-50 text-slate-700 border border-slate-200 text-sm font-medium rounded-lg transition-colors cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="button"
              @click="handleConfirm"
              :class="[
                'px-4 py-2 text-white text-sm font-semibold rounded-lg transition-colors cursor-pointer',
                isDanger()
                  ? 'bg-rose-600 hover:bg-rose-700'
                  : 'bg-slate-900 hover:bg-slate-800'
              ]"
            >
              {{ isDanger() ? 'Delete' : 'Confirm' }}
            </button>
          </div>
        </div>
      </Transition>
    </div>
  </Transition>
</template>
