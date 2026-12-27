<script setup>
import { onMounted } from 'vue'
import { Heart, ChevronRight, Trash2 } from 'lucide-vue-next'
import { useCartStore } from '../stores/cart'
import { useWishlistStore } from '../stores/wishlist'
import { useUIStore } from '../stores/ui'
import WishlistCard from '../components/WishlistCard.vue'
import ProductSkeletonCard from '../components/ProductSkeletonCard.vue'

const cartStore = useCartStore()
const wishlistStore = useWishlistStore()
const uiStore = useUIStore()

onMounted(() => {
  wishlistStore.fetchWishlist()
})

const removeFromWishlist = async (id) => {
  if (await uiStore.confirm('Remove Item', 'Are you sure you want to remove this item from your wishlist?', 'danger')) {
    wishlistStore.removeFromWishlist(id)
  }
}

const clearWishlist = async () => {
  if (await uiStore.confirm('Clear Wishlist', 'Remove all saved items from your wishlist?', 'danger')) {
    await wishlistStore.clearWishlist()
    uiStore.toast('Wishlist cleared', 'info')
  }
}

const moveToCart = (item) => {
  try {
    cartStore.addToCart(item, 1, item.sizes?.[0] || 'M', item.colors?.[0] || 'Black')
    removeFromWishlist(item._id)
  } catch (err) {
    uiStore.toast(err.message || 'Cannot move to cart', 'error')
  }
}
</script>

<template>
  <div class="bg-slate-50/60 min-h-screen pb-20">

    <!-- Clean Page Header -->
    <div class="bg-white border-b border-slate-200/80">
      <nav class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-3 sm:py-4 border-b border-slate-100 flex items-center text-[10px] sm:text-sm text-slate-500">
        <router-link to="/" class="hover:text-indigo-600 transition-colors">Home</router-link>
        <ChevronRight class="w-3 h-3 sm:w-4 sm:h-4 mx-1 sm:mx-2 text-slate-400" />
        <span class="text-slate-900 font-medium truncate">Wishlist</span>
      </nav>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4 sm:py-6">
        <div class="flex items-baseline justify-between gap-4">
          <h1 class="text-2xl sm:text-3xl font-bold text-slate-900 tracking-tight">
            Wishlist
          </h1>
          <div class="flex items-center gap-3">
            <span class="text-xs sm:text-sm font-medium text-slate-500 tabular-nums">
              {{ wishlistStore.items.length }} {{ wishlistStore.items.length === 1 ? 'item' : 'items' }}
            </span>
            <button
              v-if="wishlistStore.items.length > 0"
              @click="clearWishlist"
              class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold text-rose-600 bg-rose-50 hover:bg-rose-100 border border-rose-200/70 transition-colors cursor-pointer"
            >
              <Trash2 class="w-3.5 h-3.5" />
              <span>Clear Wishlist</span>
            </button>
          </div>
        </div>
      </div>
    </div>

    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-8">
      <!-- Loading -->
      <div v-if="wishlistStore.loading" class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
        <ProductSkeletonCard v-for="i in 4" :key="i" />
      </div>

      <!-- Empty State -->
      <div
        v-else-if="wishlistStore.items.length === 0"
        class="bg-white rounded-2xl border border-slate-200/90 py-16 px-6 text-center"
      >
        <div class="w-12 h-12 rounded-xl bg-slate-100 text-slate-500 flex items-center justify-center mx-auto mb-4">
          <Heart class="w-5 h-5" />
        </div>
        <h2 class="text-lg font-bold text-slate-900">
          Your wishlist is empty
        </h2>
        <p class="text-sm text-slate-500 mt-1.5 max-w-sm mx-auto mb-6">
          Save items you like while browsing and find them here anytime.
        </p>
        <router-link
          to="/shop"
          class="inline-flex items-center justify-center px-5 py-2.5 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-semibold transition-colors"
        >
          Browse shop
        </router-link>
      </div>

      <!-- Wishlist Grid -->
      <div v-else class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
        <WishlistCard
          v-for="item in wishlistStore.items"
          :key="item._id"
          :item="item"
          @remove="removeFromWishlist"
        />
      </div>
    </div>

  </div>
</template>
