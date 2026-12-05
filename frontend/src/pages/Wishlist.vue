<script setup>
import { onMounted } from 'vue'
import { Heart, ChevronRight } from 'lucide-vue-next'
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

const moveToCart = (item) => {
  cartStore.addToCart(item, 1, item.sizes?.[0] || 'M', item.colors?.[0] || 'Black')
  removeFromWishlist(item._id)
}
</script>

<template>
  <div class="bg-slate-50/60 min-h-screen pb-20">

    <!-- Clean Page Header -->
    <div class="bg-white border-b border-slate-200/80">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-4 pb-6 sm:pt-5 sm:pb-8">
        <nav class="flex items-center gap-1.5 text-xs text-slate-400 mb-3">
          <router-link to="/" class="hover:text-slate-900 transition-colors">Home</router-link>
          <ChevronRight class="w-3.5 h-3.5 text-slate-300" />
          <span class="text-slate-900 font-medium">Wishlist</span>
        </nav>

        <div class="flex items-baseline justify-between gap-4">
          <h1 class="text-2xl sm:text-3xl font-bold text-slate-900 tracking-tight">
            Wishlist
          </h1>
          <span class="text-xs sm:text-sm font-medium text-slate-500 tabular-nums">
            {{ wishlistStore.items.length }} {{ wishlistStore.items.length === 1 ? 'item' : 'items' }}
          </span>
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
          class="inline-flex items-center justify-center px-5 py-2.5 bg-slate-900 hover:bg-slate-800 text-white rounded-lg text-sm font-semibold transition-colors"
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
