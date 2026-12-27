<script setup>
import { ref, computed, onMounted, onUnmounted, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { 
  Plus, Edit2, Trash2, Search, X, ImagePlus, Loader2, 
  Package, Tag, DollarSign, Layers, Palette, Check, AlertCircle, Sparkles, UploadCloud,
  Image as ImageIcon, Eye, EyeOff, ChevronLeft, ChevronRight, List, LayoutGrid,
  BarChart3, Heart, ShoppingCart, Calendar, TrendingUp, Printer
} from 'lucide-vue-next'
import { useProductStore } from '../../stores/product'
import { useCategoryStore } from '../../stores/category'
import { useUIStore } from '../../stores/ui'
import api from '../../api/axios'
import logoImg from '../../assets/logo_Next-Gen.jpg'

const productStore = useProductStore()
const categoryStore = useCategoryStore()
const ui = useUIStore()
const route = useRoute()
const router = useRouter()

const showModal = ref(false)
const showStatsModal = ref(false)
const selectedStatsProductId = ref(null)
const selectedStatsProduct = computed(() => productStore.products.find(p => p._id === selectedStatsProductId.value))
const analyticsDetails = ref({ cartUsers: [], wishlistUsers: [], boughtUsers: [] })
const isLoadingAnalytics = ref(false)
const expandedStat = ref(null)
const editingId = ref(null)
const searchQuery = ref('')
const selectedCategoryFilter = ref('all')
const stockFilter = ref(route.query.stock === 'low' ? 'low' : 'all')
const sortBy = ref('default') // default | most_bought | bought_only
const dateFilter = ref('all') // all | today | month | year
const now = new Date()
const selectedMonth = ref(
  `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`
)
const selectedYear = ref(String(now.getFullYear()))
const orders = ref([])
const isSaving = ref(false)

const viewMode = ref('list')
const currentPage = ref(1)
const itemsPerPage = ref(10)

const fetchOrders = async () => {
  try {
    const { data } = await api.get('/orders')
    orders.value = Array.isArray(data) ? data : []
  } catch (err) {
    console.error('Failed to fetch orders for product sales filter:', err)
  }
}

onMounted(() => {
  productStore.fetchProducts()
  categoryStore.fetchCategories()
  fetchOrders()
  window.addEventListener('system:order_updated', fetchOrders)
})

onUnmounted(() => {
  window.removeEventListener('system:order_updated', fetchOrders)
})

// Available size presets
const PRESET_SIZES = ['XS', 'S', 'M', 'L', 'XL', '2XL', 'Free Size']

// Preset colors palette
const PRESET_COLORS = [
  { name: 'Black', hex: '#0f172a' },
  { name: 'White', hex: '#ffffff' },
  { name: 'Gray', hex: '#64748b' },
  { name: 'Navy', hex: '#1e3a8a' },
  { name: 'Blue', hex: '#3b82f6' },
  { name: 'Red', hex: '#ef4444' },
  { name: 'Green', hex: '#10b981' },
  { name: 'Yellow', hex: '#f59e0b' },
  { name: 'Pink', hex: '#ec4899' },
  { name: 'Purple', hex: '#8b5cf6' },
  { name: 'Beige', hex: '#f5f5dc' },
  { name: 'Brown', hex: '#78350f' },
]

const form = ref({
  name: '',
  description: '',
  price: 0,
  discount: 0,
  category: 'Men',
  subCategory: '',
  hasVariants: true,
  generalStock: 0,
  colorVariants: [
    { color: 'Black', hex: '#0f172a', image: '', images: [], isUploading: false, sizeVariants: [], customSizeInput: '' }
  ],
  generalImages: []
})

const availableSubcategories = computed(() => {
  const selectedCat = categoryStore.categories.find(c => c.name === form.value.category)
  return selectedCat ? selectedCat.subcategories : []
})

const availableYears = computed(() => {
  const years = new Set([String(new Date().getFullYear())])
  for (const o of orders.value) {
    if (o.createdAt) years.add(String(new Date(o.createdAt).getFullYear()))
  }
  return Array.from(years).sort((a, b) => Number(b) - Number(a))
})

const periodOrders = computed(() => {
  if (dateFilter.value === 'all') return orders.value
  const today = new Date()
  return orders.value.filter(o => {
    if (!o.createdAt) return false
    const d = new Date(o.createdAt)
    if (Number.isNaN(d.getTime())) return false
    if (dateFilter.value === 'today') {
      return (
        d.getFullYear() === today.getFullYear() &&
        d.getMonth() === today.getMonth() &&
        d.getDate() === today.getDate()
      )
    }
    if (dateFilter.value === 'month') {
      const ym = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`
      return ym === selectedMonth.value
    }
    if (dateFilter.value === 'year') {
      return String(d.getFullYear()) === selectedYear.value
    }
    return true
  })
})

const salesByProduct = computed(() => {
  const map = {}
  for (const order of periodOrders.value) {
    for (const item of (order.orderItems || [])) {
      const pid = typeof item.product === 'object' ? item.product?._id : item.product
      if (!pid) continue
      const key = String(pid)
      if (!map[key]) map[key] = { qty: 0, revenue: 0 }
      const qty = Number(item.qty) || 0
      const price = Number(item.price) || 0
      map[key].qty += qty
      map[key].revenue += qty * price
    }
  }
  return map
})

const getProductSoldQty = (product) => {
  const fromOrders = salesByProduct.value[String(product._id)]?.qty
  if (dateFilter.value === 'all') {
    return fromOrders !== undefined ? fromOrders : (Number(product.salesCount) || 0)
  }
  return fromOrders || 0
}

const getProductSoldRevenue = (product) => {
  return salesByProduct.value[String(product._id)]?.revenue || 0
}

// Filtered products for the table
const filteredProducts = computed(() => {
  const list = productStore.products.filter(p => {
    const matchesSearch = !searchQuery.value || 
      p.name.toLowerCase().includes(searchQuery.value.toLowerCase()) ||
      p.category?.toLowerCase().includes(searchQuery.value.toLowerCase()) ||
      (p.colors && p.colors.some(c => c.toLowerCase().includes(searchQuery.value.toLowerCase())))

    const matchesCategory = selectedCategoryFilter.value === 'all' || 
      p.category?.toLowerCase() === selectedCategoryFilter.value.toLowerCase()

    const matchesStock =
      stockFilter.value === 'all' ||
      (stockFilter.value === 'low' && (p.stock ?? 0) <= 5) ||
      (stockFilter.value === 'in_stock' && (p.stock ?? 0) > 0)

    const matchesBought =
      sortBy.value !== 'bought_only' || getProductSoldQty(p) > 0

    return matchesSearch && matchesCategory && matchesStock && matchesBought
  })

  if (sortBy.value === 'most_bought' || sortBy.value === 'bought_only') {
    return [...list].sort((a, b) => getProductSoldQty(b) - getProductSoldQty(a))
  }
  return list
})

watch([selectedCategoryFilter, stockFilter, searchQuery, sortBy, dateFilter, selectedMonth, selectedYear], () => {
  currentPage.value = 1
})

watch(
  () => route.query.stock,
  (val) => {
    stockFilter.value = val === 'low' ? 'low' : 'all'
  }
)

const setStockFilter = (val) => {
  stockFilter.value = val
  const nextQuery = { ...route.query }
  if (val === 'low') nextQuery.stock = 'low'
  else delete nextQuery.stock
  router.replace({ query: nextQuery })
}

const totalPages = computed(() => Math.ceil(filteredProducts.value.length / itemsPerPage.value) || 1)

const paginatedProducts = computed(() => {
  const start = (currentPage.value - 1) * itemsPerPage.value
  const end = start + itemsPerPage.value
  return filteredProducts.value.slice(start, end)
})

const nextPage = () => {
  if (currentPage.value < totalPages.value) currentPage.value++
}

const prevPage = () => {
  if (currentPage.value > 1) currentPage.value--
}

const periodLabel = computed(() => {
  if (dateFilter.value === 'today') {
    return `Today (${new Date().toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' })})`
  }
  if (dateFilter.value === 'month' && selectedMonth.value) {
    const [y, m] = selectedMonth.value.split('-').map(Number)
    return new Date(y, m - 1, 1).toLocaleDateString('en-US', { month: 'long', year: 'numeric' })
  }
  if (dateFilter.value === 'year') {
    return `Year ${selectedYear.value}`
  }
  return 'All Time'
})

const escapeHtml = (str) =>
  String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')

const printProductsPdf = () => {
  const list = filteredProducts.value
  if (list.length === 0) {
    ui.toast('No products to export for this filter.', 'error')
    return
  }

  const win = window.open('', '_blank', 'width=980,height=760')
  if (!win) {
    ui.toast('Please allow pop-ups to print or save PDF.', 'error')
    return
  }

  const totalSoldUnits = list.reduce((s, p) => s + getProductSoldQty(p), 0)
  const totalSalesRev = list.reduce((s, p) => s + getProductSoldRevenue(p), 0)
  const totalStockUnits = list.reduce((s, p) => s + Number(p.stock || 0), 0)
  const lowOrOutCount = list.filter((p) => Number(p.stock || 0) <= 5).length

  const logoUrl = new URL(logoImg, window.location.href).href
  const generatedAt = new Date().toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  })

  const sortText =
    sortBy.value === 'most_bought'
      ? 'Most Bought (High → Low)'
      : sortBy.value === 'bought_only'
        ? 'Bought Only (> 0 sold)'
        : 'Default Catalog Order'

  const rowsHtml = list
    .map((p, idx) => {
      const soldQty = getProductSoldQty(p)
      const soldRev = getProductSoldRevenue(p)
      const stockNum = Number(p.stock || 0)
      const stockBadge =
        stockNum > 10
          ? `<span class="badge badge-paid"><span class="dot dot-paid"></span>${stockNum} in stock</span>`
          : stockNum > 0
            ? `<span class="badge badge-unpaid"><span class="dot dot-unpaid"></span>${stockNum} low</span>`
            : `<span class="badge badge-danger"><span class="dot dot-danger"></span>Out of Stock</span>`

      const soldBadge =
        soldQty > 0
          ? `<span class="badge badge-delivered">${soldQty} sold</span>`
          : `<span class="badge badge-pending">0 sold</span>`

      const catLabel = p.subCategory ? `${p.category} › ${p.subCategory}` : (p.category || '—')
      const sizesLabel = Array.isArray(p.sizes) && p.sizes.length ? p.sizes.join(', ') : '—'

      return `
        <tr>
          <td class="muted">${idx + 1}</td>
          <td>
            <div class="cust-name">${escapeHtml(p.name)}</div>
            <div class="cust-phone">Sizes: ${escapeHtml(sizesLabel)}</div>
          </td>
          <td class="method">${escapeHtml(catLabel)}</td>
          <td class="right amount">${escapeHtml(formatProductPrice(p))}</td>
          <td class="center">${soldBadge}</td>
          <td class="right amount">$${soldRev.toFixed(2)}</td>
          <td>${stockBadge}</td>
        </tr>
      `
    })
    .join('')

  win.document.write(`
    <!doctype html>
    <html>
      <head>
        <meta charset="utf-8" />
        <title>Next-Gen Inventory Statement - ${escapeHtml(periodLabel.value)}</title>
        <style>
          @page { size: A4; margin: 15mm 16mm; }
          * { box-sizing: border-box; }
          body {
            margin: 0;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
            color: #0f172a;
            background: #ffffff;
            -webkit-print-color-adjust: exact;
            print-color-adjust: exact;
          }
          .header {
            display: flex;
            justify-content: space-between;
            align-items: flex-end;
            padding-bottom: 18px;
            border-bottom: 1.5px solid #0f172a;
            margin-bottom: 20px;
          }
          .brand {
            display: flex;
            flex-direction: column;
            gap: 6px;
          }
          .brand img {
            height: 56px;
            width: auto;
            max-width: 230px;
            object-fit: contain;
            object-position: left center;
            margin-left: -8px;
            display: block;
          }
          .brand-addr {
            font-size: 10px;
            color: #64748b;
            letter-spacing: 0.01em;
          }
          .doc-meta {
            text-align: right;
          }
          .doc-title {
            font-size: 16px;
            font-weight: 800;
            letter-spacing: 0.08em;
            text-transform: uppercase;
            color: #0f172a;
          }
          .doc-grid {
            margin-top: 6px;
            font-size: 10.5px;
            color: #475569;
            line-height: 1.5;
          }
          .doc-grid strong {
            color: #0f172a;
            font-weight: 600;
          }

          /* Unified clean metric strip */
          .metrics {
            display: grid;
            grid-template-columns: repeat(4, 1fr);
            border: 1px solid #e2e8f0;
            border-radius: 6px;
            margin-bottom: 22px;
            background: #fafafa;
          }
          .metric {
            padding: 12px 14px;
            border-right: 1px solid #e2e8f0;
          }
          .metric:last-child {
            border-right: none;
          }
          .metric-label {
            font-size: 9px;
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 0.07em;
            color: #64748b;
          }
          .metric-value {
            font-size: 18px;
            font-weight: 700;
            color: #0f172a;
            margin-top: 4px;
            font-variant-numeric: tabular-nums;
            letter-spacing: -0.02em;
          }
          .metric-note {
            font-size: 9.5px;
            color: #64748b;
            margin-top: 2px;
          }

          /* Minimalist Ledger Table */
          table {
            width: 100%;
            border-collapse: collapse;
            font-size: 11px;
          }
          thead { display: table-header-group; }
          tr { break-inside: avoid; }
          th {
            text-align: left;
            font-size: 9px;
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 0.07em;
            color: #475569;
            padding: 9px 8px;
            border-top: 1px solid #e2e8f0;
            border-bottom: 1.5px solid #0f172a;
            background: #f8fafc;
          }
          td {
            padding: 9px 8px;
            border-bottom: 1px solid #f1f5f9;
            vertical-align: middle;
          }
          tbody tr:last-child td {
            border-bottom: 1.5px solid #cbd5e1;
          }
          .muted { color: #94a3b8; width: 24px; font-size: 10px; }
          .cust-name { font-weight: 600; color: #0f172a; }
          .cust-phone { font-size: 9.5px; color: #64748b; margin-top: 1px; }
          .center { text-align: center; color: #334155; }
          .right { text-align: right; }
          .method { font-size: 10px; font-weight: 600; color: #475569; }
          .amount { font-weight: 600; font-variant-numeric: tabular-nums; color: #0f172a; }

          .badge {
            display: inline-flex;
            align-items: center;
            gap: 5px;
            font-size: 10px;
            font-weight: 600;
          }
          .dot {
            width: 5px;
            height: 5px;
            border-radius: 50%;
            display: inline-block;
          }
          .dot-paid { background: #059669; }
          .dot-unpaid { background: #d97706; }
          .dot-danger { background: #e11d48; }
          .badge-paid { color: #047857; }
          .badge-unpaid { color: #b45309; }
          .badge-danger { color: #be123c; }
          .badge-delivered { color: #0369a1; }
          .badge-pending { color: #64748b; }

          /* Summary & Sign-off */
          .bottom-grid {
            margin-top: 22px;
            display: flex;
            justify-content: space-between;
            align-items: flex-end;
            gap: 24px;
            break-inside: avoid;
          }
          .signoff {
            display: flex;
            gap: 32px;
            font-size: 10px;
            color: #64748b;
          }
          .sig-line {
            width: 145px;
            border-top: 1px solid #cbd5e1;
            padding-top: 5px;
            margin-top: 26px;
          }
          .summary-box {
            width: 240px;
            font-size: 11px;
          }
          .summary-row {
            display: flex;
            justify-content: space-between;
            padding: 5px 0;
            color: #475569;
            font-variant-numeric: tabular-nums;
          }
          .summary-row.total {
            border-top: 1.5px solid #0f172a;
            margin-top: 4px;
            padding-top: 8px;
            font-weight: 800;
            font-size: 13.5px;
            color: #0f172a;
          }
          .footer {
            margin-top: 28px;
            padding-top: 10px;
            border-top: 1px solid #e2e8f0;
            display: flex;
            justify-content: space-between;
            font-size: 9.5px;
            color: #94a3b8;
          }
        </style>
      </head>
      <body>
        <div class="header">
          <div class="brand">
            <img src="${logoUrl}" alt="Next-Gen Logo" />
            <div class="brand-addr">Next-Gen Streetwear · Phnom Penh, Cambodia</div>
          </div>
          <div class="doc-meta">
            <div class="doc-title">Inventory Statement</div>
            <div class="doc-grid">
              Period: <strong>${escapeHtml(periodLabel.value)}</strong> · Sort: <strong>${escapeHtml(sortText)}</strong><br/>
              Issued: ${escapeHtml(generatedAt)}
            </div>
          </div>
        </div>

        <div class="metrics">
          <div class="metric">
            <div class="metric-label">Products</div>
            <div class="metric-value">${list.length}</div>
            <div class="metric-note">${totalStockUnits} total units in stock</div>
          </div>
          <div class="metric">
            <div class="metric-label">Units Sold</div>
            <div class="metric-value">${totalSoldUnits}</div>
            <div class="metric-note">Period: ${escapeHtml(periodLabel.value)}</div>
          </div>
          <div class="metric">
            <div class="metric-label">Sales Revenue</div>
            <div class="metric-value">$${totalSalesRev.toFixed(2)}</div>
            <div class="metric-note">Filtered product sales</div>
          </div>
          <div class="metric">
            <div class="metric-label">Low / Out Stock</div>
            <div class="metric-value">${lowOrOutCount}</div>
            <div class="metric-note">Products ≤ 5 units left</div>
          </div>
        </div>

        <table>
          <thead>
            <tr>
              <th>#</th>
              <th>Product</th>
              <th>Category</th>
              <th class="right">Price</th>
              <th class="center">Sold</th>
              <th class="right">Revenue</th>
              <th>Stock</th>
            </tr>
          </thead>
          <tbody>
            ${rowsHtml}
          </tbody>
        </table>

        <div class="bottom-grid">
          <div class="signoff">
            <div class="sig-line">Prepared by (Admin)</div>
            <div class="sig-line">Verified by</div>
          </div>
          <div class="summary-box">
            <div class="summary-row">
              <span>Total Units Sold</span>
              <span>${totalSoldUnits}</span>
            </div>
            <div class="summary-row">
              <span>Remaining Stock</span>
              <span>${totalStockUnits}</span>
            </div>
            <div class="summary-row total">
              <span>Total Revenue</span>
              <span>$${totalSalesRev.toFixed(2)}</span>
            </div>
          </div>
        </div>

        <div class="footer">
          <span>Next-Gen Streetwear · Admin Console</span>
          <span>Statement Period: ${escapeHtml(periodLabel.value)}</span>
        </div>

        <script>
          window.onload = function() {
            setTimeout(function() { window.print(); }, 250);
          };
        <\/script>
      </body>
    </html>
  `)
  win.document.close()
}

// Quick stats
const totalProducts = computed(() => productStore.products.length)
const totalInStock = computed(() => productStore.products.filter(p => p.stock > 0).length)
const totalLowStock = computed(() => productStore.products.filter(p => p.stock <= 5).length)

const formatProductPrice = (product) => {
  const variantPrices = (product?.colorVariants || [])
    .flatMap(v => v.sizeVariants || [])
    .map(sv => Number(sv.price))
    .filter(p => Number.isFinite(p) && p > 0)

  const base = Number(product?.price || 0)
  if (base > 0) return `$${base.toFixed(2)}`
  if (variantPrices.length > 0) {
    const min = Math.min(...variantPrices)
    const max = Math.max(...variantPrices)
    return min === max ? `$${min.toFixed(2)}` : `$${min.toFixed(2)} – $${max.toFixed(2)}`
  }
  return '$0.00'
}

// Modal open/close
const openAddModal = () => {
  editingId.value = null
  const defaultSizes = ['M', 'L']
  form.value = {
    name: '',
    description: '',
    price: 0,
    discount: 0,
    category: categoryStore.categories[0]?.name || 'Men',
    subCategory: '',
    hasVariants: true,
    generalStock: 0,
    colorVariants: [
      { color: 'White', hex: '#ffffff', images: [], isUploading: false, customSizeInput: '', sizeVariants: defaultSizes.map(s => ({ size: s, stock: 0, price: '' })) },
      { color: 'Black', hex: '#0f172a', images: [], isUploading: false, customSizeInput: '', sizeVariants: defaultSizes.map(s => ({ size: s, stock: 0, price: '' })) }
    ],
    generalImages: []
  }
  showModal.value = true
}

const openEditModal = (product) => {
  editingId.value = product._id
  
  // Parse sizes
  const sizes = Array.isArray(product.sizes) ? product.sizes : (product.sizes ? product.sizes.split(',').map(s => s.trim()) : [])

  // Parse colorVariants
  let variants = []
  if (product.colorVariants && product.colorVariants.length > 0) {
    variants = product.colorVariants.map(v => {
      let varImgs = []
      if (Array.isArray(v.images) && v.images.length > 0) {
        varImgs = [...v.images]
      } else if (v.image) {
        varImgs = [v.image]
      }
      return {
        color: v.color,
        hex: getColorHex(v.color),
        images: varImgs,
        isUploading: false,
        sizeVariants: v.sizeVariants && v.sizeVariants.length > 0 
          ? v.sizeVariants.map(sv => ({ ...sv, images: sv.images || (sv.image ? [sv.image] : []) }))
          : sizes.map(size => ({ size, stock: v.stock || 0, price: product.price, images: [] }))
      }
    })
  } else if (product.colors && product.colors.length > 0) {
    // Map legacy colors to variants
    const colorsList = Array.isArray(product.colors) ? product.colors : product.colors.split(',').map(c => c.trim())
    const prodImages = product.images || (product.image ? [product.image] : [])
    variants = colorsList.map((c, idx) => ({
      color: c,
      hex: getColorHex(c),
      images: prodImages[idx] ? [prodImages[idx]] : (prodImages[0] ? [prodImages[0]] : []),
      isUploading: false,
      sizeVariants: sizes.map(size => ({ size, stock: product.stock || 0, price: product.price, images: [] }))
    }))
  } else {
    variants = [{ 
      color: 'Black', 
      hex: '#0f172a', 
      images: [], 
      isUploading: false, 
      sizeVariants: sizes.map(size => ({ size, stock: product.stock || 0, price: product.price, images: [] })) 
    }]
  }

  // Ensure each variant has customSizeInput
  variants = variants.map(v => ({ ...v, customSizeInput: '' }))

  const hasVariants = sizes.length > 0 || (product.colors && product.colors.length > 0) || (product.colorVariants && product.colorVariants.length > 0)

  form.value = {
    name: product.name,
    description: product.description,
    price: product.price,
    discount: product.discount || 0,
    category: product.category,
    subCategory: product.subCategory || '',
    hasVariants: !!hasVariants,
    generalStock: product.stock || 0,
    colorVariants: variants,
    generalImages: product.images || []
  }
  showModal.value = true
}

const fetchAnalyticsDetails = async (productId) => {
  try {
    const res = await api.get(`/products/${productId}/analytics-details`)
    analyticsDetails.value = res.data
  } catch (error) {
    console.error(error)
  }
}

const openStatsModal = async (product) => {
  selectedStatsProductId.value = product._id
  showStatsModal.value = true
  expandedStat.value = null
  isLoadingAnalytics.value = true
  await fetchAnalyticsDetails(product._id)
  isLoadingAnalytics.value = false
}

watch(() => selectedStatsProduct.value, async (newVal, oldVal) => {
  if (showStatsModal.value && newVal && oldVal && newVal._id === oldVal._id) {
    // If modal is open and the product's stats changed via SSE, silently refresh details
    await fetchAnalyticsDetails(newVal._id)
  }
}, { deep: true })

const toggleStatExpand = (stat) => {
  if (expandedStat.value === stat) expandedStat.value = null
  else expandedStat.value = stat
}

// Per-variant size management
const toggleVariantSize = (variant, size) => {
  if (!variant.sizeVariants) variant.sizeVariants = []
  const idx = variant.sizeVariants.findIndex(s => s.size === size)
  if (idx === -1) {
    variant.sizeVariants.push({ size, stock: 0, images: [] })
  } else {
    variant.sizeVariants.splice(idx, 1)
  }
}

const addVariantCustomSize = (variant) => {
  const trimmed = (variant.customSizeInput || '').trim().toUpperCase()
  if (trimmed && !variant.sizeVariants?.find(s => s.size === trimmed)) {
    if (!variant.sizeVariants) variant.sizeVariants = []
    variant.sizeVariants.push({ size: trimmed, stock: 0, images: [] })
    variant.customSizeInput = ''
  }
}

const removeVariantSize = (variant, sIdx) => {
  variant.sizeVariants.splice(sIdx, 1)
}

// Color variant management
const addColorVariant = () => {
  form.value.colorVariants.push({
    color: '',
    hex: '#64748b',
    images: [],
    isUploading: false,
    customSizeInput: '',
    sizeVariants: []
  })
}

const addSizesOnlyVariant = () => {
  form.value.colorVariants = [{
    color: 'Default',
    hex: 'transparent',
    images: [],
    isUploading: false,
    customSizeInput: '',
    sizeVariants: []
  }]
}

const removeColorVariant = (index) => {
  form.value.colorVariants.splice(index, 1)
}

const selectPresetColor = (variant, preset) => {
  variant.color = preset.name
  variant.hex = preset.hex
}

// Upload bulk images specifically for a color variant
const uploadVariantImages = async (variant, event) => {
  const files = event.target.files
  if (!files || files.length === 0) return

  variant.isUploading = true
  const formData = new FormData()
  for (let i = 0; i < files.length; i++) {
    formData.append('images', files[i])
  }

  try {
    const res = await api.post('/upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' }
    })
    if (res.data.urls && res.data.urls.length > 0) {
      if (!variant.images) variant.images = []
      variant.images = [...variant.images, ...res.data.urls]
      ui.toast(`Uploaded ${res.data.urls.length} photos for ${variant.color || 'color'}!`, 'success')
    }
  } catch (err) {
    ui.toast('Failed to upload images', 'error')
  } finally {
    variant.isUploading = false
    event.target.value = ''
  }
}

const removeVariantImage = (variant, index) => {
  variant.images.splice(index, 1)
}

const uploadSizeImage = async (sv, event) => {
  const files = event.target.files
  if (!files || files.length === 0) return

  sv.isUploading = true
  const formData = new FormData()
  for (let i = 0; i < files.length; i++) {
    formData.append('images', files[i])
  }

  try {
    const res = await api.post('/upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' }
    })
    if (res.data.urls && res.data.urls.length > 0) {
      if (!sv.images) sv.images = []
      sv.images = [...sv.images, ...res.data.urls]
      ui.toast(`Uploaded ${res.data.urls.length} photos for size ${sv.size}!`, 'success')
    }
  } catch (err) {
    ui.toast('Failed to upload size images', 'error')
  } finally {
    sv.isUploading = false
    event.target.value = ''
  }
}

const removeSizeImage = (sv, index) => {
  if (sv.images) {
    sv.images.splice(index, 1)
  }
}

// Upload general images
const isUploadingGeneral = ref(false)
const generalFileInputRef = ref(null)

const uploadGeneralImages = async (event) => {
  const files = event.target.files
  if (!files || files.length === 0) return

  isUploadingGeneral.value = true
  const formData = new FormData()
  for (let i = 0; i < files.length; i++) {
    formData.append('images', files[i])
  }

  try {
    const res = await api.post('/upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' }
    })
    form.value.generalImages = [...form.value.generalImages, ...res.data.urls]
    ui.toast('Gallery images uploaded', 'success')
  } catch (err) {
    ui.toast('Failed to upload gallery images', 'error')
  } finally {
    isUploadingGeneral.value = false
    if (generalFileInputRef.value) generalFileInputRef.value.value = ''
  }
}

const removeGeneralImage = (index) => {
  form.value.generalImages.splice(index, 1)
}

// Color hex helper
function getColorHex(colorName) {
  if (!colorName) return '#94a3b8'
  if (colorName.startsWith('#') || colorName.startsWith('rgb')) return colorName
  const match = PRESET_COLORS.find(c => c.name.toLowerCase() === colorName.toLowerCase())
  return match ? match.hex : '#94a3b8'
}

// Save Product
const saveProduct = async () => {
  if (!form.value.name.trim()) {
    ui.toast('Product name is required', 'error')
    return
  }

  // Filter valid color variants and map to new sizeVariants schema
  const validVariants = form.value.hasVariants ? form.value.colorVariants
    .filter(v => v.color.trim())
    .map(v => {
      const imgs = v.images || (v.image ? [v.image] : [])
      const sizeVariants = (v.sizeVariants || []).map(sv => ({
        size: sv.size,
        stock: Number(sv.stock) || 0,
        price: sv.price ? Number(sv.price) : undefined,
        images: sv.images || []
      }))
      return {
        color: v.color.trim(),
        image: imgs[0] || '',
        images: imgs,
        sizeVariants
      }
    }) : []

  // Aggregate all images (all variant images first, then general images)
  const allVariantImages = validVariants.flatMap(v => v.images).filter(Boolean)
  // Gather size images too
  const allSizeImages = validVariants.flatMap(v => v.sizeVariants.flatMap(sv => sv.images || [])).filter(Boolean)
  const allImages = [...new Set([...allVariantImages, ...allSizeImages, ...form.value.generalImages])]

  if (allImages.length === 0) {
    ui.toast('Please upload at least one image (for a color or in general gallery)', 'error')
    return
  }

  // Total stock = sum of all size stocks across all color variants
  const totalStock = form.value.hasVariants 
    ? validVariants.reduce((sum, v) => sum + v.sizeVariants.reduce((s2, sv) => s2 + (Number(sv.stock) || 0), 0), 0)
    : (Number(form.value.generalStock) || 0)

  // Aggregate all sizes across all color variants (unique)
  const allSizes = form.value.hasVariants ? [...new Set(validVariants.flatMap(v => v.sizeVariants.map(sv => sv.size)))] : []

  const variantPrices = validVariants
    .flatMap(v => v.sizeVariants || [])
    .map(sv => Number(sv.price))
    .filter(p => Number.isFinite(p) && p > 0)
  const resolvedPrice = Number(form.value.price) > 0
    ? Number(form.value.price)
    : (variantPrices.length > 0 ? Math.min(...variantPrices) : 0)

  const payload = {
    name: form.value.name,
    description: form.value.description,
    price: resolvedPrice,
    discount: Number(form.value.discount || 0),
    stock: totalStock,
    category: form.value.category,
    subCategory: form.value.subCategory,
    sizes: allSizes,
    colors: form.value.hasVariants ? validVariants.map(v => v.color) : [],
    colorVariants: validVariants,
    images: allImages
  }

  isSaving.value = true
  try {
    if (editingId.value) {
      await productStore.updateProduct(editingId.value, payload)
      ui.toast('Product updated successfully!', 'success')
    } else {
      await productStore.createProduct(payload)
      ui.toast('Product created successfully!', 'success')
    }
    showModal.value = false
  } catch (error) {
    ui.toast(error.message || 'Failed to save product', 'error')
  } finally {
    isSaving.value = false
  }
}

const deleteProduct = async (id) => {
  if (await ui.confirm('Delete Product', 'Are you sure you want to delete this product? This action cannot be undone.', 'danger')) {
    try {
      await productStore.deleteProduct(id)
      ui.toast('Product deleted', 'success')
    } catch (error) {
      ui.toast(error || 'Failed to delete product', 'error')
    }
  }
}

const togglePublish = async (product) => {
  try {
    const newStatus = product.isPublished === false ? true : false
    await productStore.updateProduct(product._id, { isPublished: newStatus })
    ui.toast(`Product ${newStatus ? 'published' : 'unpublished'} successfully`, 'success')
  } catch (error) {
    ui.toast('Failed to update product visibility', 'error')
  }
}
</script>

<template>
  <div class="space-y-8">
    
    <!-- Top Bar with Header & Stats -->
    <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
      <div>
        <h1 class="text-3xl font-extrabold text-slate-900 tracking-tight flex items-center gap-2.5">
          <Package class="w-8 h-8 text-indigo-600" />
          <span>Product Inventory</span>
        </h1>
        <p class="text-sm text-slate-500 mt-1">Manage your catalog, stock, sizes, and color-specific images.</p>
      </div>

      <div class="flex flex-wrap items-center gap-3">
        <button
          @click="printProductsPdf"
          class="inline-flex items-center justify-center gap-2 bg-white hover:bg-slate-50 active:scale-95 text-slate-700 border border-slate-200 font-semibold px-4 py-3 rounded-2xl shadow-sm transition-all cursor-pointer"
        >
          <Printer class="w-4 h-4 text-blue-600" />
          <span>Export PDF</span>
        </button>

        <button
          @click="openAddModal"
          class="inline-flex items-center justify-center gap-2 bg-indigo-600 hover:bg-indigo-700 active:scale-95 text-white font-semibold px-5 py-3 rounded-2xl shadow-lg shadow-indigo-600/25 transition-all"
        >
          <Plus class="w-5 h-5" />
          <span>Add New Product</span>
        </button>
      </div>
    </div>

    <!-- Quick Stats Cards -->
    <div class="grid grid-cols-1 sm:grid-cols-3 gap-5">
      <div class="bg-white rounded-2xl p-5 border border-slate-100 shadow-sm flex items-center gap-4">
        <div class="w-12 h-12 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center flex-shrink-0">
          <Package class="w-6 h-6" />
        </div>
        <div>
          <p class="text-xs font-semibold uppercase text-slate-400">Total Products</p>
          <p class="text-2xl font-black text-slate-900">{{ totalProducts }}</p>
        </div>
      </div>

      <div class="bg-white rounded-2xl p-5 border border-slate-100 shadow-sm flex items-center gap-4">
        <div class="w-12 h-12 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center flex-shrink-0">
          <Check class="w-6 h-6" />
        </div>
        <div>
          <p class="text-xs font-semibold uppercase text-slate-400">In Stock</p>
          <p class="text-2xl font-black text-slate-900">{{ totalInStock }}</p>
        </div>
      </div>

      <div
        @click="setStockFilter(stockFilter === 'low' ? 'all' : 'low')"
        :class="stockFilter === 'low' ? 'border-amber-400 ring-2 ring-amber-400/20' : 'border-slate-100 hover:border-amber-200'"
        class="bg-white rounded-2xl p-5 border shadow-sm flex items-center gap-4 cursor-pointer transition"
        title="Click to filter low / out of stock products"
      >
        <div class="w-12 h-12 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center flex-shrink-0">
          <AlertCircle class="w-6 h-6" />
        </div>
        <div>
          <p class="text-xs font-semibold uppercase text-slate-400">Low / Out of Stock</p>
          <p class="text-2xl font-black text-slate-900">{{ totalLowStock }}</p>
        </div>
      </div>
    </div>

    <!-- Table Container -->
    <div class="bg-white rounded-3xl shadow-sm border border-slate-100 overflow-hidden">
      
      <!-- Filter Bar -->
      <div class="p-5 border-b border-slate-100 bg-slate-50/60 flex flex-col md:flex-row gap-4 items-center justify-between">
        <div class="relative w-full md:w-80">
          <Search class="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
          <input
            v-model="searchQuery"
            type="text"
            placeholder="Search by title, category, or color..."
            class="w-full pl-10 pr-4 py-2.5 bg-white border border-slate-200 rounded-xl text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none transition-all"
          />
        </div>

        <div class="flex flex-wrap items-center gap-3 w-full md:w-auto">
          <select
            v-model="selectedCategoryFilter"
            class="py-2.5 px-3.5 bg-white border border-slate-200 rounded-xl text-sm text-slate-700 outline-none focus:border-indigo-500 font-medium"
          >
            <option value="all">All Categories</option>
            <option v-for="cat in categoryStore.categories" :key="cat._id" :value="cat.name">{{ cat.name }}</option>
          </select>
          <select
            :value="stockFilter"
            @change="setStockFilter($event.target.value)"
            :class="stockFilter === 'low' ? 'border-amber-400 bg-amber-50 text-amber-800' : 'border-slate-200 bg-white text-slate-700'"
            class="py-2.5 px-3.5 border rounded-xl text-sm outline-none focus:border-indigo-500 font-medium cursor-pointer"
          >
            <option value="all">All Stock</option>
            <option value="low">Low Stock (≤ 5)</option>
            <option value="in_stock">In Stock</option>
          </select>
          <select
            v-model="sortBy"
            :class="sortBy !== 'default' ? 'border-indigo-400 bg-indigo-50 text-indigo-800' : 'border-slate-200 bg-white text-slate-700'"
            class="py-2.5 px-3.5 border rounded-xl text-sm outline-none focus:border-indigo-500 font-medium cursor-pointer"
          >
            <option value="default">Sort: Default</option>
            <option value="most_bought">Most Bought (High → Low)</option>
            <option value="bought_only">Bought Only (&gt; 0 sold)</option>
          </select>
          <span class="text-xs text-slate-400 font-medium whitespace-nowrap">
            Showing {{ filteredProducts.length }} items
          </span>
          <!-- View Toggle -->
          <div class="hidden sm:flex items-center p-1 bg-slate-100 rounded-xl border border-slate-200/60">
            <button
              @click="viewMode = 'list'"
              :class="viewMode === 'list' ? 'bg-white text-indigo-600 shadow-xs' : 'text-slate-500 hover:text-slate-800'"
              class="p-1.5 rounded-lg transition cursor-pointer"
            >
              <List class="w-4 h-4" />
            </button>
            <button
              @click="viewMode = 'grid'"
              :class="viewMode === 'grid' ? 'bg-white text-indigo-600 shadow-xs' : 'text-slate-500 hover:text-slate-800'"
              class="p-1.5 rounded-lg transition cursor-pointer"
            >
              <LayoutGrid class="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>

      <!-- Sales Period Filter Row -->
      <div class="px-5 py-3 border-b border-slate-100 bg-white flex flex-wrap items-center justify-between gap-3">
        <div class="flex flex-wrap items-center gap-2">
          <span class="text-xs font-semibold text-slate-500 flex items-center gap-1.5 mr-1">
            <Calendar class="w-3.5 h-3.5 text-slate-400" />
            Sales Period:
          </span>
          <div class="inline-flex items-center gap-1 bg-slate-100/80 p-1 rounded-xl border border-slate-200/80">
            <button
              v-for="df in [
                { key: 'all', label: 'All Time' },
                { key: 'today', label: 'Today' },
                { key: 'month', label: 'Monthly' },
                { key: 'year', label: 'Yearly' },
              ]"
              :key="df.key"
              @click="dateFilter = df.key"
              :class="dateFilter === df.key
                ? 'bg-slate-900 text-white shadow-sm'
                : 'text-slate-600 hover:text-slate-900'"
              class="px-3 py-1 rounded-lg text-xs font-semibold transition cursor-pointer"
            >
              {{ df.label }}
            </button>
          </div>

          <input
            v-if="dateFilter === 'month'"
            v-model="selectedMonth"
            type="month"
            class="px-3 py-1.5 bg-slate-50 border border-slate-200 rounded-xl text-xs font-semibold text-slate-700 outline-none focus:border-indigo-500"
          />

          <select
            v-if="dateFilter === 'year'"
            v-model="selectedYear"
            class="px-3 py-1.5 bg-slate-50 border border-slate-200 rounded-xl text-xs font-semibold text-slate-700 outline-none focus:border-indigo-500"
          >
            <option v-for="y in availableYears" :key="y" :value="y">{{ y }}</option>
          </select>
        </div>

        <button
          @click="sortBy = sortBy === 'most_bought' ? 'default' : 'most_bought'"
          :class="sortBy === 'most_bought'
            ? 'bg-indigo-600 text-white border-indigo-600 shadow-sm'
            : 'bg-blue-50 text-blue-700 border-blue-200 hover:bg-blue-100'"
          class="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-xl text-xs font-bold border transition cursor-pointer"
        >
          <TrendingUp class="w-3.5 h-3.5" />
          {{ sortBy === 'most_bought' ? 'Sorting: Most Bought ✓' : 'Most Bought' }}
        </button>
      </div>

      <!-- List View -->
      <div v-if="viewMode === 'list'" class="overflow-x-auto">
        <table class="w-full text-left text-sm">
          <thead class="text-xs uppercase font-bold tracking-wider text-slate-400 bg-slate-50/50 border-b border-slate-100">
            <tr>
              <th class="py-4 px-6">Product</th>
              <th class="py-4 px-6">Category</th>
              <th class="py-4 px-6">Price</th>
              <th class="py-4 px-6">Colors & Variants</th>
              <th class="py-4 px-6">Sold</th>
              <th class="py-4 px-6">Stock Status</th>
              <th class="py-4 px-6 text-right">Actions</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            <template v-if="productStore.loading">
              <tr v-for="i in 5" :key="i" class="animate-pulse">
                <td class="py-4 px-6">
                  <div class="flex items-center gap-3.5">
                    <div class="w-14 h-14 rounded-2xl bg-slate-200"></div>
                    <div class="space-y-2">
                      <div class="h-4 bg-slate-200 rounded w-32"></div>
                      <div class="h-3 bg-slate-200 rounded w-24"></div>
                    </div>
                  </div>
                </td>
                <td class="py-4 px-6"><div class="h-6 bg-slate-200 rounded-full w-16"></div></td>
                <td class="py-4 px-6"><div class="h-4 bg-slate-200 rounded w-12"></div></td>
                <td class="py-4 px-6"><div class="h-5 bg-slate-200 rounded w-20"></div></td>
                <td class="py-4 px-6"><div class="h-6 bg-slate-200 rounded-full w-20"></div></td>
                <td class="py-4 px-6"><div class="h-8 bg-slate-200 rounded w-24 float-right"></div></td>
              </tr>
            </template>
            <tr v-else-if="filteredProducts.length === 0">
              <td colspan="6" class="py-12 text-center text-slate-400">
                <Package class="w-8 h-8 mx-auto mb-2 text-slate-300" />
                No products found matching your search.
              </td>
            </tr>
            <tr
              v-else
              v-for="product in paginatedProducts"
              :key="product._id"
              class="hover:bg-slate-50/70 transition-colors group"
            >
              <!-- Thumbnail & Name -->
              <td class="py-4 px-6">
                <div class="flex items-center gap-3.5">
                  <div class="w-14 h-14 rounded-2xl bg-slate-100 overflow-hidden flex-shrink-0 border border-slate-100">
                    <img
                      :src="product.images && product.images.length > 0 ? product.images[0] : 'https://via.placeholder.com/150'"
                      :alt="product.name"
                      class="w-full h-full object-cover group-hover:scale-105 transition-transform"
                    />
                  </div>
                  <div>
                    <div class="flex items-center gap-2">
                      <h4 class="font-bold text-slate-900 group-hover:text-indigo-600 transition-colors line-clamp-1">
                        {{ product.name }}
                      </h4>
                      <span v-if="product.createdAt && new Date(product.createdAt) > new Date(Date.now() - 3 * 24 * 60 * 60 * 1000)" class="px-1.5 py-0.5 rounded text-[9px] font-bold uppercase tracking-widest bg-rose-500 text-white shrink-0">New</span>
                    </div>
                    <p class="text-xs text-slate-400 line-clamp-1">
                      {{ product.sizes && product.sizes.length ? `Sizes: ${product.sizes.join(', ')}` : 'No sizes specified' }}
                    </p>
                  </div>
                </div>
              </td>

              <!-- Category -->
              <td class="py-4 px-6">
                <span class="inline-flex items-center px-2.5 py-1 rounded-full text-xs font-semibold bg-indigo-50 text-indigo-700">
                  {{ product.category }}
                </span>
                <span v-if="product.subCategory" class="text-xs text-slate-400 block mt-0.5">
                  {{ product.subCategory }}
                </span>
              </td>

              <!-- Price -->
              <td class="py-4 px-6 font-bold text-slate-900">
                {{ formatProductPrice(product) }}
              </td>

              <!-- Color Variants Preview -->
              <td class="py-4 px-6">
                <div v-if="product.colorVariants && product.colorVariants.filter(cv => cv.color && cv.color.toLowerCase() !== 'default' && cv.color.toLowerCase() !== 'no color').length > 0" class="flex items-center gap-1.5 flex-wrap">
                  <div
                    v-for="cv in product.colorVariants.filter(cv => cv.color && cv.color.toLowerCase() !== 'default' && cv.color.toLowerCase() !== 'no color')"
                    :key="cv.color"
                    class="relative group/color"
                  >
                    <div
                      class="w-5 h-5 rounded-full border border-white shadow-sm ring-1 ring-slate-200"
                      :style="{ backgroundColor: getColorHex(cv.color) }"
                      :title="`${cv.color} ${cv.image ? '(has photo)' : ''}`"
                    ></div>
                    <!-- Mini hover thumbnail if variant has image -->
                    <div
                      v-if="cv.image"
                      class="absolute bottom-full mb-1 left-1/2 -translate-x-1/2 hidden group-hover/color:block z-30 bg-white p-1 rounded-lg shadow-xl border border-slate-200 w-16 h-16 pointer-events-none"
                    >
                      <img :src="cv.image" class="w-full h-full object-cover rounded" />
                    </div>
                  </div>
                  <span class="text-[11px] text-slate-400 font-medium ml-1">
                    ({{ product.colorVariants.filter(cv => cv.color && cv.color.toLowerCase() !== 'default' && cv.color.toLowerCase() !== 'no color').length }} colors)
                  </span>
                </div>
                <div v-else-if="product.colors && product.colors.filter(c => c && c.toLowerCase() !== 'default' && c.toLowerCase() !== 'no color').length > 0" class="flex items-center gap-1">
                  <div
                    v-for="c in product.colors.filter(c => c && c.toLowerCase() !== 'default' && c.toLowerCase() !== 'no color')"
                    :key="c"
                    class="w-4 h-4 rounded-full border border-white shadow-sm ring-1 ring-slate-200"
                    :style="{ backgroundColor: getColorHex(c) }"
                    :title="c"
                  ></div>
                </div>
                <span v-else class="text-xs text-slate-400">None</span>
              </td>

              <!-- Sold in selected period -->
              <td class="py-4 px-6">
                <div class="flex flex-col">
                  <span
                    class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-bold w-fit"
                    :class="getProductSoldQty(product) > 0 ? 'bg-blue-50 text-blue-700' : 'bg-slate-100 text-slate-500'"
                  >
                    {{ getProductSoldQty(product) }} sold
                  </span>
                  <span v-if="getProductSoldRevenue(product) > 0" class="text-[11px] text-slate-400 font-medium mt-0.5 tabular-nums">
                    ${{ getProductSoldRevenue(product).toFixed(2) }}
                  </span>
                </div>
              </td>

              <!-- Stock Status -->
              <td class="py-4 px-6">
                <span
                  class="inline-flex items-center px-2.5 py-1 rounded-full text-xs font-semibold"
                  :class="product.stock > 10 ? 'bg-emerald-50 text-emerald-700' : product.stock > 0 ? 'bg-amber-50 text-amber-700' : 'bg-rose-50 text-rose-700'"
                >
                  {{ product.stock > 0 ? `${product.stock} in stock` : 'Out of Stock' }}
                </span>
              </td>

              <!-- Actions -->
              <td class="py-4 px-6 text-right">
                <div class="flex items-center justify-end gap-2">
                  <button
                    @click="togglePublish(product)"
                    class="w-8 h-8 rounded-xl bg-slate-100 flex items-center justify-center transition-colors cursor-pointer"
                    :class="product.isPublished === false ? 'hover:bg-amber-50 hover:text-amber-600 text-slate-400' : 'hover:bg-emerald-50 hover:text-emerald-600 text-slate-600'"
                    :title="product.isPublished === false ? 'Publish Product' : 'Unpublish Product'"
                  >
                    <EyeOff v-if="product.isPublished === false" class="w-4 h-4" />
                    <Eye v-else class="w-4 h-4" />
                  </button>
                  <button
                    @click="openStatsModal(product)"
                    class="w-8 h-8 rounded-xl bg-slate-100 hover:bg-emerald-50 hover:text-emerald-600 text-slate-600 flex items-center justify-center transition-colors cursor-pointer"
                    title="Product Analytics"
                  >
                    <BarChart3 class="w-4 h-4" />
                  </button>
                  <button
                    @click="openEditModal(product)"
                    class="w-8 h-8 rounded-xl bg-slate-100 hover:bg-indigo-50 hover:text-indigo-600 text-slate-600 flex items-center justify-center transition-colors cursor-pointer"
                    title="Edit Product"
                  >
                    <Edit2 class="w-4 h-4" />
                  </button>
                  <button
                    @click="deleteProduct(product._id)"
                    class="w-8 h-8 rounded-xl bg-slate-100 hover:bg-rose-50 hover:text-rose-600 text-slate-600 flex items-center justify-center transition-colors cursor-pointer"
                    title="Delete Product"
                  >
                    <Trash2 class="w-4 h-4" />
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Grid View -->
      <div v-else class="p-6">
        <!-- Loading Skeletons for Grid -->
        <div v-if="productStore.loading" class="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-6">
          <div v-for="i in 8" :key="i" class="bg-slate-50 border border-slate-100 rounded-3xl p-4 animate-pulse">
            <div class="aspect-square bg-slate-200 rounded-2xl mb-4"></div>
            <div class="space-y-2">
              <div class="h-4 bg-slate-200 rounded w-3/4"></div>
              <div class="h-3 bg-slate-200 rounded w-1/2"></div>
              <div class="h-6 bg-slate-200 rounded-full w-1/3 mt-2"></div>
            </div>
          </div>
        </div>
        
        <!-- Empty state for Grid -->
        <div v-else-if="filteredProducts.length === 0" class="py-12 text-center text-slate-400">
          <Package class="w-8 h-8 mx-auto mb-2 text-slate-300" />
          No products found matching your search.
        </div>

        <!-- Products Grid -->
        <div v-else class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6">
          <div v-for="product in paginatedProducts" :key="product._id" class="bg-white border border-slate-200 hover:border-indigo-200 hover:shadow-lg transition-all rounded-3xl overflow-hidden group flex flex-col">
            <!-- Image -->
            <div class="relative aspect-[4/5] bg-slate-100 overflow-hidden">
              <img :src="product.images?.[0] || 'https://via.placeholder.com/400'" class="w-full h-full object-cover group-hover:scale-105 transition-transform duration-500" />
              <!-- Status Badges overlay -->
              <div class="absolute top-3 right-3 flex flex-col gap-2 items-end">
                <span v-if="product.stock === 0" class="px-2.5 py-1 bg-rose-600/90 text-white text-[10px] font-bold uppercase rounded-lg shadow-sm">Out of Stock</span>
                <span v-else-if="product.stock <= 5" class="px-2.5 py-1 bg-amber-500/90 text-white text-[10px] font-bold uppercase rounded-lg shadow-sm">Low Stock</span>
                <span v-if="product.isPublished === false" class="px-2.5 py-1 bg-slate-900/80 text-white text-[10px] font-bold uppercase rounded-lg shadow-sm flex items-center gap-1"><EyeOff class="w-3 h-3"/> Hidden</span>
              </div>
            </div>
            
            <!-- Details -->
            <div class="p-5 flex-1 flex flex-col">
              <div class="flex items-start justify-between gap-3 mb-1">
                <h3 class="font-bold text-slate-900 text-sm line-clamp-1" :title="product.name">{{ product.name }}</h3>
                <span class="font-black text-indigo-600">{{ formatProductPrice(product) }}</span>
              </div>
              <p class="text-xs text-slate-400 mb-3 flex-1">{{ product.category }} {{ product.subCategory ? `› ${product.subCategory}` : '' }}</p>
              
              <!-- Colors -->
              <div v-if="product.colorVariants?.length" class="flex items-center gap-1 mb-4">
                <div v-for="cv in product.colorVariants.slice(0,5)" :key="cv.color" class="w-4 h-4 rounded-full ring-1 ring-slate-200 shadow-sm" :style="{ backgroundColor: getColorHex(cv.color) }" :title="cv.color"></div>
                <span v-if="product.colorVariants.length > 5" class="text-[10px] text-slate-400">+{{ product.colorVariants.length - 5 }}</span>
              </div>
              <div v-else-if="product.colors?.length" class="flex items-center gap-1 mb-4">
                <div v-for="c in product.colors.slice(0,5)" :key="c" class="w-4 h-4 rounded-full ring-1 ring-slate-200 shadow-sm" :style="{ backgroundColor: getColorHex(c) }" :title="c"></div>
                <span v-if="product.colors.length > 5" class="text-[10px] text-slate-400">+{{ product.colors.length - 5 }}</span>
              </div>
              <div v-else class="h-4 mb-4"></div>
              
              <div class="mt-auto pt-4 border-t border-slate-100 flex items-center justify-between gap-2">
                <button @click="togglePublish(product)" class="p-2 rounded-xl text-slate-400 hover:text-indigo-600 hover:bg-indigo-50 transition-colors cursor-pointer" :title="product.isPublished === false ? 'Publish' : 'Unpublish'">
                  <EyeOff v-if="product.isPublished === false" class="w-4 h-4 text-amber-500" />
                  <Eye v-else class="w-4 h-4" />
                </button>
                <div class="flex items-center gap-2">
                  <button @click="openStatsModal(product)" class="p-1.5 bg-slate-100 hover:bg-emerald-50 text-slate-500 hover:text-emerald-600 rounded-xl transition-colors cursor-pointer" title="Analytics">
                    <BarChart3 class="w-4 h-4" />
                  </button>
                  <button @click="openEditModal(product)" class="px-3 py-1.5 bg-slate-100 hover:bg-indigo-50 text-slate-600 hover:text-indigo-700 text-xs font-bold rounded-xl transition-colors flex items-center justify-center gap-1.5 cursor-pointer">
                    <Edit2 class="w-3.5 h-3.5" /> Edit
                  </button>
                  <button @click="deleteProduct(product._id)" class="p-1.5 bg-slate-100 hover:bg-rose-50 text-slate-500 hover:text-rose-600 rounded-xl transition-colors cursor-pointer">
                    <Trash2 class="w-4 h-4" />
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- Pagination -->
      <div class="p-4 border-t border-slate-100 flex items-center justify-between bg-slate-50/50 rounded-b-3xl">
        <span class="text-xs text-slate-500 font-medium">
          Showing <span class="font-bold text-slate-900">{{ filteredProducts.length ? (currentPage - 1) * itemsPerPage + 1 : 0 }}</span> to <span class="font-bold text-slate-900">{{ Math.min(currentPage * itemsPerPage, filteredProducts.length) }}</span> of <span class="font-bold text-slate-900">{{ filteredProducts.length }}</span> items
        </span>
        <div class="flex items-center gap-1.5">
          <button
            @click="prevPage"
            :disabled="currentPage === 1"
            class="w-8 h-8 rounded-lg flex items-center justify-center border transition"
            :class="currentPage === 1 ? 'border-transparent text-slate-300' : 'bg-white border-slate-200 text-slate-600 hover:border-indigo-300 hover:text-indigo-600 hover:bg-indigo-50'"
          >
            <ChevronLeft class="w-4 h-4" />
          </button>
          <div class="flex items-center gap-1">
            <template v-for="page in totalPages" :key="page">
              <button
                v-if="Math.abs(page - currentPage) <= 1 || page === 1 || page === totalPages"
                @click="currentPage = page"
                class="min-w-[32px] h-8 rounded-lg text-xs font-bold transition flex items-center justify-center px-2 cursor-pointer"
                :class="currentPage === page ? 'bg-indigo-600 text-white shadow-xs' : 'hover:bg-slate-100 text-slate-600'"
              >
                {{ page }}
              </button>
              <span v-else-if="Math.abs(page - currentPage) === 2 && page > 1 && page < totalPages" class="text-slate-400 px-1 text-xs">...</span>
            </template>
          </div>
          <button
            @click="nextPage"
            :disabled="currentPage === totalPages"
            class="w-8 h-8 rounded-lg flex items-center justify-center border transition cursor-pointer"
            :class="currentPage === totalPages ? 'border-transparent text-slate-300' : 'bg-white border-slate-200 text-slate-600 hover:border-indigo-300 hover:text-indigo-600 hover:bg-indigo-50'"
          >
            <ChevronRight class="w-4 h-4" />
          </button>
        </div>
      </div>
    </div>

    <!-- ADD / EDIT PRODUCT MODAL (PREMIUM REDESIGN) -->
    <div v-if="showModal" class="fixed inset-0 z-50 overflow-y-auto bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4 sm:p-6" @click.self="showModal = false">
      <div class="relative w-full max-w-3xl bg-white rounded-3xl shadow-2xl overflow-hidden border border-slate-100 max-h-[90vh] flex flex-col" @click.stop>
        
        <!-- Modal Header -->
        <div class="px-6 py-5 border-b border-slate-100 flex items-center justify-between bg-slate-50/70">
          <div>
            <h2 class="text-xl font-bold text-slate-900">
              {{ editingId ? 'Edit Product' : 'Add New Product' }}
            </h2>
            <p class="text-xs text-slate-500 mt-0.5">
              Set product attributes, sizes, and specific photos for every color variant.
            </p>
          </div>
          <button
            @click="showModal = false"
            class="w-9 h-9 rounded-full bg-slate-100 hover:bg-slate-200 text-slate-500 hover:text-slate-800 flex items-center justify-center transition-colors"
          >
            <X class="w-5 h-5" />
          </button>
        </div>

        <!-- Modal Body (Scrollable) -->
        <form id="product-form" @submit.prevent="saveProduct" class="p-6 sm:p-8 overflow-y-auto space-y-7 flex-grow">
          
          <!-- Section 1: General Details -->
          <div class="space-y-4">
            <h3 class="text-xs uppercase font-bold tracking-wider text-indigo-600 flex items-center gap-1.5">
              <Tag class="w-4 h-4" />
              <span>Basic Information</span>
            </h3>

            <div>
              <label class="block text-xs font-bold uppercase tracking-wider text-slate-700 mb-1.5">
                Product Title *
              </label>
              <input
                v-model="form.name"
                type="text"
                required
                placeholder="e.g. Classic Oversized Cotton Hoodie"
                class="w-full rounded-xl border border-slate-200 px-4 py-3 text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none transition-all"
              />
            </div>

            <div>
              <label class="block text-xs font-bold uppercase tracking-wider text-slate-700 mb-1.5">
                Description *
              </label>
              <textarea
                v-model="form.description"
                rows="3"
                required
                placeholder="Describe fabric, fit, styling suggestions and details..."
                class="w-full rounded-xl border border-slate-200 px-4 py-3 text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none transition-all"
              ></textarea>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label class="block text-xs font-bold uppercase tracking-wider text-slate-700 mb-1.5">
                  Price ($ USD) *
                </label>
                <div class="relative">
                  <span class="absolute left-3.5 top-3 text-slate-400 font-bold">$</span>
                  <input
                    v-model="form.price"
                    type="number"
                    step="0.01"
                    min="0"
                    required
                    class="w-full rounded-xl border border-slate-200 pl-8 pr-4 py-3 text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none font-semibold transition-all"
                  />
                </div>
              </div>
              <div>
                <label class="block text-xs font-bold uppercase tracking-wider text-slate-700 mb-1.5">
                  Discount (%)
                </label>
                <div class="relative">
                  <span class="absolute left-3.5 top-3 text-slate-400 font-bold">%</span>
                  <input
                    v-model="form.discount"
                    type="number"
                    step="1"
                    min="0"
                    max="100"
                    class="w-full rounded-xl border border-slate-200 pl-8 pr-4 py-3 text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none font-semibold transition-all"
                  />
                </div>
              </div>
            </div>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 mt-4">
              <div>
                <label class="block text-xs font-bold uppercase tracking-wider text-slate-700 mb-1.5">
                  Category *
                </label>
                <select
                  v-model="form.category"
                  @change="form.subCategory = ''"
                  class="w-full rounded-xl border border-slate-200 px-4 py-3 text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none transition-all bg-white font-medium"
                >
                  <option v-for="cat in categoryStore.categories" :key="cat._id" :value="cat.name">{{ cat.name }}</option>
                  <option v-if="categoryStore.categories.length === 0" value="Men">Men</option>
                </select>
              </div>

              <div>
                <label class="block text-xs font-bold uppercase tracking-wider text-slate-700 mb-1.5">
                  Subcategory
                </label>
                <select
                  v-model="form.subCategory"
                  class="w-full rounded-xl border border-slate-200 px-4 py-3 text-sm focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none transition-all bg-white font-medium"
                >
                  <option value="">None (Standard)</option>
                  <option v-for="sub in availableSubcategories" :key="sub" :value="sub">{{ sub }}</option>
                </select>
              </div>
            </div>
          </div>



          <!-- Toggle Has Variants -->
          <div class="pt-4 border-t border-slate-100">
            <label class="flex items-center gap-4 cursor-pointer p-5 bg-slate-50 border border-slate-200 rounded-2xl hover:bg-slate-100/80 transition-colors shadow-sm">
              <div class="relative inline-flex items-center cursor-pointer shrink-0">
                <input type="checkbox" v-model="form.hasVariants" class="sr-only peer">
                <div class="w-12 h-6 sm:h-7 bg-slate-300 peer-focus:outline-none rounded-full peer peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] sm:after:top-[3px] after:left-[2px] sm:after:left-[3px] after:bg-white after:border-slate-300 after:border after:rounded-full after:h-5 sm:after:h-[22px] after:w-5 sm:after:w-[22px] after:transition-all peer-checked:bg-indigo-600 peer-checked:shadow-lg peer-checked:shadow-indigo-600/30"></div>
              </div>
              <div>
                <h3 class="text-sm font-bold text-slate-900">Product has Variants (Colors & Sizes)</h3>
                <p class="text-xs text-slate-500 mt-0.5">Turn off for simple products like perfumes, accessories, or electronics.</p>
              </div>
            </label>
          </div>

          <!-- General Stock (only if NO variants) -->
          <div v-if="!form.hasVariants" class="pt-4 space-y-2">
            <label class="block text-xs font-bold uppercase tracking-wider text-slate-700">
              Total Stock Available *
            </label>
            <div class="relative">
              <Layers class="w-5 h-5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
              <input v-model.number="form.generalStock" type="number" min="0" placeholder="0" class="w-full max-w-xs pl-10 pr-4 py-3 bg-white rounded-xl border border-slate-200 text-sm font-bold focus:border-indigo-500 focus:ring-2 focus:ring-indigo-500/20 outline-none transition-all" />
            </div>
            <p class="text-xs text-slate-500">Since this product has no variants, how many do you have in stock in total?</p>
          </div>

          <!-- Section 3: Color Variants with Specific Photos (THE REQUESTED FEATURE) -->
          <div v-if="form.hasVariants" class="space-y-4 pt-4 border-t border-slate-100">
            <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <div>
                <h3 class="text-xs uppercase font-bold tracking-wider text-indigo-600 flex items-center gap-1.5">
                  <Palette class="w-4 h-4" />
                  <span>Color Variants & Color-Specific Images</span>
                </h3>
                <p class="text-xs text-slate-500 mt-0.5">
                  Upload separate photos for each color! The frontend will dynamically show the exact image when a customer picks that color.
                </p>
              </div>

              <div class="flex items-center gap-2">
                <button
                  type="button"
                  @click="addSizesOnlyVariant"
                  class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold text-xs rounded-xl transition-colors"
                  v-if="form.colorVariants.length === 0 || (form.colorVariants.length > 0 && form.colorVariants[0].color !== 'Default')"
                >
                  <span>No Color (Sizes Only)</span>
                </button>
                <button
                  type="button"
                  @click="addColorVariant"
                  class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-indigo-50 hover:bg-indigo-100 text-indigo-700 font-bold text-xs rounded-xl transition-colors"
                >
                  <Plus class="w-4 h-4" />
                  <span>Add Color</span>
                </button>
              </div>
            </div>

            <!-- List of Color Variant Cards -->
            <div class="space-y-3">
              <div
                v-for="(variant, vIdx) in form.colorVariants"
                :key="vIdx"
                class="p-4 sm:p-5 rounded-2xl border border-slate-200 bg-slate-50/50 space-y-3.5 hover:border-indigo-200 transition-colors"
              >
                <!-- Top row: Color Indicator & Name & Presets & Upload Button & Delete -->
                <div class="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
                  <div class="flex items-center gap-2.5 flex-1 w-full sm:w-auto">
                    <!-- Hide Color Name input if it's the 'Default' non-color variant -->
                    <template v-if="variant.color === 'Default'">
                      <div class="px-4 py-2 bg-slate-200 rounded-xl text-xs font-bold text-slate-600 shadow-inner">Sizes & Bulk Images Only (No Color)</div>
                    </template>
                    <template v-else>
                      <div
                        class="w-7 h-7 rounded-full border-2 border-white shadow-sm ring-1 ring-slate-300 flex-shrink-0"
                        :style="{ backgroundColor: variant.hex || getColorHex(variant.color) }"
                      ></div>
                      <input
                        v-model="variant.color"
                        type="text"
                        placeholder="Color name (e.g. Brown, Black, White)"
                        class="flex-1 max-w-xs rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold focus:border-indigo-500 outline-none bg-white shadow-xs"
                        required
                      />
                      
                      <!-- Quick Preset Dots -->
                      <div class="hidden sm:flex items-center gap-1.5 flex-wrap">
                        <span class="text-[10px] text-slate-400 font-bold uppercase">Presets:</span>
                        <button
                          v-for="pColor in PRESET_COLORS"
                          :key="pColor.name"
                          type="button"
                          @click="selectPresetColor(variant, pColor)"
                          class="w-4 h-4 rounded-full border border-white shadow-xs hover:scale-125 transition-transform"
                          :style="{ backgroundColor: pColor.hex }"
                          :title="pColor.name"
                        ></button>
                      </div>
                    </template>
                  </div>

                  <!-- Actions: Bulk Upload Button & Delete Variant -->
                  <div class="flex items-center gap-2 self-end sm:self-center">
                    <label class="cursor-pointer px-3.5 py-2 bg-white hover:bg-indigo-50 border border-slate-200 hover:border-indigo-300 text-indigo-600 text-xs font-bold rounded-xl flex items-center gap-1.5 transition-colors shadow-xs">
                      <Loader2 v-if="variant.isUploading" class="w-3.5 h-3.5 animate-spin" />
                      <UploadCloud v-else class="w-3.5 h-3.5" />
                      <span>{{ variant.isUploading ? 'Uploading...' : `+ Upload ${variant.color || 'Color'} Photos` }}</span>
                      <input
                        type="file"
                        multiple
                        accept="image/*"
                        class="hidden"
                        :disabled="variant.isUploading"
                        @change="uploadVariantImages(variant, $event)"
                      />
                    </label>

                    <button
                      v-if="form.colorVariants.length > 1"
                      type="button"
                      @click="removeColorVariant(vIdx)"
                      class="w-8 h-8 rounded-xl bg-white hover:bg-rose-50 text-slate-400 hover:text-rose-600 border border-slate-200 flex items-center justify-center transition-colors"
                      title="Remove this color"
                    >
                      <Trash2 class="w-4 h-4" />
                    </button>
                  </div>
                </div>

                <!-- Per-variant Sizes & Stock -->
                <div class="space-y-2 bg-white/60 p-3 rounded-xl border border-slate-200/60">
                  <div class="flex items-center gap-1.5 mb-1">
                    <Layers class="w-3.5 h-3.5 text-indigo-500" />
                    <span class="text-[10px] text-slate-600 font-bold uppercase tracking-wider">Sizes & Stock for {{ variant.color || 'this color' }}</span>
                  </div>

                  <!-- Size Preset Toggle Buttons -->
                  <div class="flex items-center gap-1.5 flex-wrap">
                    <button
                      v-for="size in PRESET_SIZES"
                      :key="size"
                      type="button"
                      @click="toggleVariantSize(variant, size)"
                      :class="[
                        'px-2.5 py-1 rounded-lg text-[10px] font-bold uppercase tracking-wider border transition-all',
                        variant.sizeVariants?.find(s => s.size === size)
                          ? 'bg-indigo-600 text-white border-indigo-600 shadow-sm scale-105'
                          : 'bg-white text-slate-600 border-slate-200 hover:border-indigo-300 hover:bg-indigo-50'
                      ]"
                    >
                      {{ size }}
                    </button>

                    <!-- Custom size input -->
                    <div class="flex items-center gap-1 ml-1">
                      <input
                        v-model="variant.customSizeInput"
                        type="text"
                        placeholder="Custom..."
                        @keydown.enter.prevent="addVariantCustomSize(variant)"
                        class="w-24 rounded-lg border border-slate-200 px-2 py-1 text-[10px] focus:border-indigo-400 outline-none"
                      />
                      <button
                        type="button"
                        @click="addVariantCustomSize(variant)"
                        class="px-2 py-1 bg-slate-100 hover:bg-indigo-100 hover:text-indigo-700 text-slate-600 text-[10px] font-bold rounded-lg transition-colors whitespace-nowrap"
                      >+ Add</button>
                    </div>
                  </div>

                  <!-- Stock inputs per selected size -->
                  <div v-if="variant.sizeVariants && variant.sizeVariants.length > 0" class="flex flex-wrap gap-2 pt-1">
                    <div
                      v-for="(sv, sIdx) in variant.sizeVariants"
                      :key="sIdx"
                      class="flex items-center bg-white border border-slate-200 rounded-lg shadow-sm overflow-hidden"
                    >
                      <span class="text-[11px] font-bold text-slate-700 bg-slate-50 px-2 py-1.5 border-r border-slate-200 min-w-[28px] text-center">{{ sv.size }}</span>
                      <input
                        v-model.number="sv.stock"
                        type="number"
                        min="0"
                        placeholder="Stock"
                        class="w-14 px-2 py-1.5 text-xs font-bold focus:bg-indigo-50 focus:text-indigo-700 outline-none text-center"
                        title="Stock for this size"
                      />
                      <div class="border-l border-slate-200 flex items-center bg-slate-50 group focus-within:bg-indigo-50">
                        <span class="text-[11px] text-slate-400 pl-2 font-bold group-focus-within:text-indigo-500">$</span>
                        <input
                          v-model.number="sv.price"
                          type="number"
                          min="0"
                          step="0.01"
                          placeholder="Price"
                          class="w-16 px-1 py-1.5 text-xs font-bold focus:text-indigo-700 outline-none text-center bg-transparent placeholder-slate-300"
                          title="Optional specific price. If empty, uses main price."
                        />
                      </div>
                      
                      <!-- Image Upload for Size -->
                      <div class="border-l border-slate-200 flex items-center bg-white px-2 py-1 relative min-w-[32px] gap-1 overflow-x-auto max-w-[120px] hide-scrollbar">
                        <template v-if="sv.images && sv.images.length > 0">
                          <div v-for="(img, idx) in sv.images" :key="idx" class="relative group/simg flex-shrink-0">
                            <img :src="img" class="w-6 h-6 object-cover rounded border border-slate-200" />
                            <button
                              type="button"
                              @click="removeSizeImage(sv, idx)"
                              class="absolute -top-1 -right-1 w-3 h-3 bg-rose-600 text-white rounded-full flex items-center justify-center text-[8px] opacity-0 group-hover/simg:opacity-100 transition-opacity"
                              title="Remove"
                            >×</button>
                          </div>
                        </template>
                        <label class="cursor-pointer text-slate-400 hover:text-indigo-600 transition-colors flex-shrink-0 ml-1" title="Upload specific images for this size">
                          <Loader2 v-if="sv.isUploading" class="w-4 h-4 animate-spin text-indigo-500" />
                          <ImageIcon v-else class="w-4 h-4" />
                          <input type="file" multiple accept="image/*" class="hidden" @change="uploadSizeImage(sv, $event)" :disabled="sv.isUploading" />
                        </label>
                      </div>

                      <button
                        type="button"
                        @click="removeVariantSize(variant, sIdx)"
                        class="px-1.5 py-1.5 text-slate-300 hover:text-rose-500 transition-colors text-xs border-l border-slate-100"
                        title="Remove size"
                      >×</button>
                    </div>
                  </div>
                  <div v-else class="text-[10px] text-slate-400 italic">
                    Click size buttons above to add sizes for this color.
                  </div>
                </div>

                <!-- Bottom row: Image Gallery Strip for this color -->
                <div class="pt-2 border-t border-slate-200/60">
                  <div v-if="variant.images && variant.images.length > 0" class="flex items-center gap-2.5 overflow-x-auto pb-1">
                    <div
                      v-for="(img, imgIdx) in variant.images"
                      :key="imgIdx"
                      class="w-16 h-16 rounded-xl border-2 border-slate-200 bg-white overflow-hidden relative group/vimg flex-shrink-0 shadow-xs"
                    >
                      <img :src="img" class="w-full h-full object-cover group-hover/vimg:scale-105 transition-transform" />
                      <!-- Cover badge on first image -->
                      <span v-if="imgIdx === 0" class="absolute bottom-0 inset-x-0 bg-slate-900/80 text-[9px] text-white font-bold text-center py-0.5 pointer-events-none">
                        Cover
                      </span>
                      <!-- Remove image button -->
                      <button
                        type="button"
                        @click="removeVariantImage(variant, imgIdx)"
                        class="absolute top-1 right-1 w-4 h-4 bg-rose-600 text-white rounded-full flex items-center justify-center text-[10px] opacity-0 group-hover/vimg:opacity-100 transition-opacity shadow-sm hover:scale-110"
                        title="Remove photo"
                      >
                        ×
                      </button>
                    </div>

                    <!-- Add more photos shortcut -->
                    <label class="w-16 h-16 rounded-xl border-2 border-dashed border-slate-300 hover:border-indigo-400 hover:bg-indigo-50/50 flex flex-col items-center justify-center cursor-pointer transition-colors flex-shrink-0 text-slate-400 hover:text-indigo-600">
                      <Plus class="w-5 h-5" />
                      <span class="text-[9px] font-bold mt-0.5">+ Add</span>
                      <input
                        type="file"
                        multiple
                        accept="image/*"
                        class="hidden"
                        :disabled="variant.isUploading"
                        @change="uploadVariantImages(variant, $event)"
                      />
                    </label>

                    <span class="text-xs text-slate-500 font-medium ml-2 whitespace-nowrap">
                      {{ variant.images.length }} {{ variant.images.length === 1 ? 'photo' : 'photos' }}
                    </span>
                  </div>

                  <!-- Empty state for this color -->
                  <div v-else class="text-xs text-slate-400 italic flex items-center gap-1.5 py-1">
                    <ImagePlus class="w-4 h-4 text-slate-300" />
                    <span>No photos uploaded yet for {{ variant.color || 'this color' }}. Click "+ Upload Photos (Bulk)" above to select and upload multiple images at once!</span>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <!-- Section 4: Additional General Gallery Images -->
          <div class="space-y-3 pt-4 border-t border-slate-100">
            <div class="flex items-center justify-between">
              <div>
                <h3 class="text-xs uppercase font-bold tracking-wider text-indigo-600 flex items-center gap-1.5">
                  <ImagePlus class="w-4 h-4" />
                  <span>General Gallery Photos</span>
                </h3>
                <p class="text-xs text-slate-500 mt-0.5">Additional lookbook or angle shots for the product.</p>
              </div>

              <button
                type="button"
                @click="generalFileInputRef.click()"
                :disabled="isUploadingGeneral"
                class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold text-xs rounded-xl transition-colors disabled:opacity-50"
              >
                <Loader2 v-if="isUploadingGeneral" class="w-3.5 h-3.5 animate-spin" />
                <Plus v-else class="w-3.5 h-3.5" />
                <span>Add Photos</span>
              </button>
              <input
                ref="generalFileInputRef"
                type="file"
                multiple
                accept="image/*"
                class="hidden"
                @change="uploadGeneralImages"
              />
            </div>

            <!-- Previews -->
            <div v-if="form.generalImages.length > 0" class="flex items-center gap-2 flex-wrap">
              <div
                v-for="(img, gIdx) in form.generalImages"
                :key="gIdx"
                class="w-16 h-16 rounded-xl border border-slate-200 overflow-hidden relative group/img"
              >
                <img :src="img" class="w-full h-full object-cover" />
                <button
                  type="button"
                  @click="removeGeneralImage(gIdx)"
                  class="absolute top-1 right-1 w-5 h-5 bg-rose-600 text-white rounded-full flex items-center justify-center opacity-0 group-hover/img:opacity-100 transition-opacity text-xs"
                >
                  ×
                </button>
              </div>
            </div>
          </div>

        </form>

        <!-- Modal Footer -->
        <div class="px-6 py-4 border-t border-slate-100 bg-slate-50/70 flex items-center justify-end gap-3">
          <button
            type="button"
            @click="showModal = false"
            class="px-5 py-2.5 rounded-xl border border-slate-200 bg-white hover:bg-slate-50 text-slate-700 text-sm font-semibold transition-colors"
          >
            Cancel
          </button>

          <button
            type="submit"
            form="product-form"
            :disabled="isSaving"
            class="px-6 py-2.5 rounded-xl bg-indigo-600 hover:bg-indigo-700 active:scale-95 text-white text-sm font-bold flex items-center gap-2 shadow-lg shadow-indigo-600/25 transition-all disabled:opacity-50"
          >
            <Loader2 v-if="isSaving" class="w-4 h-4 animate-spin" />
            <span>{{ isSaving ? 'Saving Product...' : (editingId ? 'Save Changes' : 'Create Product') }}</span>
          </button>
        </div>

      </div>
    </div>

    <!-- PRODUCT STATS MODAL -->
    <div v-if="showStatsModal && selectedStatsProduct" class="fixed inset-0 z-50 overflow-y-auto bg-slate-900/60 backdrop-blur-sm flex items-center justify-center p-4 sm:p-6" @click.self="showStatsModal = false">
      <div class="relative w-full max-w-lg bg-white rounded-3xl shadow-2xl overflow-hidden border border-slate-100 flex flex-col" @click.stop>
        
        <!-- Modal Header -->
        <div class="px-6 py-5 border-b border-slate-100 flex items-center justify-between bg-slate-50/70">
          <div>
            <h2 class="text-xl font-bold text-slate-900 flex items-center gap-2">
              <BarChart3 class="w-5 h-5 text-indigo-600" />
              Product Analytics
            </h2>
            <p class="text-xs text-slate-500 mt-0.5">
              Live engagement and sales data for <span class="font-bold text-slate-700">{{ selectedStatsProduct.name }}</span>
            </p>
          </div>
          <button
            @click="showStatsModal = false"
            class="w-9 h-9 rounded-full bg-slate-100 hover:bg-slate-200 text-slate-500 hover:text-slate-800 flex items-center justify-center transition-colors"
          >
            <X class="w-5 h-5" />
          </button>
        </div>

        <!-- Modal Body -->
        <div class="p-6 space-y-4">
          <!-- Stat 1: Added to Cart -->
          <div class="rounded-2xl border border-slate-100 bg-slate-50 overflow-hidden transition-all">
            <button @click="toggleStatExpand('cart')" class="w-full flex items-center justify-between p-5 hover:bg-indigo-50/50 transition-colors cursor-pointer focus:outline-none">
              <div class="flex items-center gap-4">
                <div class="w-12 h-12 rounded-xl bg-indigo-100 text-indigo-600 flex items-center justify-center shrink-0">
                  <ShoppingCart class="w-6 h-6" />
                </div>
                <div class="text-left">
                  <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Added to Cart</p>
                  <p class="text-[11px] text-slate-500 font-medium">Logged-in users who added to cart</p>
                </div>
              </div>
              <div class="flex items-center gap-3">
                <Loader2 v-if="isLoadingAnalytics" class="w-4 h-4 animate-spin text-slate-400" />
                <p class="text-3xl font-black text-slate-900">{{ selectedStatsProduct.cartCount || 0 }}</p>
              </div>
            </button>
            <div v-if="expandedStat === 'cart' && !isLoadingAnalytics" class="p-5 pt-0 border-t border-slate-100 mt-2 bg-white">
              <p v-if="analyticsDetails.cartUsers.length === 0" class="text-sm text-slate-400 text-center py-4 italic">No identified users (only guests).</p>
              <div v-else class="space-y-3 mt-3 max-h-48 overflow-y-auto">
                <div v-for="item in analyticsDetails.cartUsers" :key="item.user?._id" class="flex items-center justify-between p-2 hover:bg-slate-50 rounded-xl transition-colors">
                  <div class="flex items-center gap-3">
                    <img :src="item.user?.image || 'https://via.placeholder.com/40'" class="w-8 h-8 rounded-full bg-slate-200 object-cover" />
                    <div>
                      <p class="text-sm font-bold text-slate-900 line-clamp-1">{{ item.user?.fullName || 'Unknown' }}</p>
                      <p class="text-xs text-slate-500">{{ item.user?.email }}</p>
                    </div>
                  </div>
                  <span class="text-xs font-bold text-indigo-600 bg-indigo-50 px-2 py-1 rounded-lg">Qty: {{ item.count }}</span>
                </div>
              </div>
              <div v-if="(selectedStatsProduct.cartCount || 0) > analyticsDetails.cartUsers.reduce((s, i) => s + i.count, 0)" class="mt-3 pt-3 border-t border-slate-100 flex items-center gap-2 text-xs text-slate-400 font-medium italic justify-center">
                <span>+ {{ (selectedStatsProduct.cartCount || 0) - analyticsDetails.cartUsers.reduce((s, i) => s + i.count, 0) }} anonymous/guest items</span>
              </div>
            </div>
          </div>

          <!-- Stat 2: Wishlist -->
          <div class="rounded-2xl border border-slate-100 bg-slate-50 overflow-hidden transition-all">
            <button @click="toggleStatExpand('wishlist')" class="w-full flex items-center justify-between p-5 hover:bg-rose-50/50 transition-colors cursor-pointer focus:outline-none">
              <div class="flex items-center gap-4">
                <div class="w-12 h-12 rounded-xl bg-rose-100 text-rose-600 flex items-center justify-center shrink-0">
                  <Heart class="w-6 h-6" />
                </div>
                <div class="text-left">
                  <p class="text-xs font-bold uppercase tracking-wider text-slate-400">In Wishlists</p>
                  <p class="text-[11px] text-slate-500 font-medium">Users saved this product</p>
                </div>
              </div>
              <div class="flex items-center gap-3">
                <Loader2 v-if="isLoadingAnalytics" class="w-4 h-4 animate-spin text-slate-400" />
                <p class="text-3xl font-black text-slate-900">{{ selectedStatsProduct.wishlistCount || 0 }}</p>
              </div>
            </button>
            <div v-if="expandedStat === 'wishlist' && !isLoadingAnalytics" class="p-5 pt-0 border-t border-slate-100 mt-2 bg-white">
              <p v-if="analyticsDetails.wishlistUsers.length === 0" class="text-sm text-slate-400 text-center py-4 italic">No users have wishlisted this.</p>
              <div v-else class="space-y-3 mt-3 max-h-48 overflow-y-auto">
                <div v-for="user in analyticsDetails.wishlistUsers" :key="user._id" class="flex items-center gap-3 p-2 hover:bg-slate-50 rounded-xl transition-colors">
                  <img :src="user.image || 'https://via.placeholder.com/40'" class="w-8 h-8 rounded-full bg-slate-200 object-cover" />
                  <div>
                    <p class="text-sm font-bold text-slate-900 line-clamp-1">{{ user.fullName }}</p>
                    <p class="text-xs text-slate-500">{{ user.email }}</p>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <!-- Stat 3: Bought -->
          <div class="rounded-2xl border border-slate-100 bg-slate-50 overflow-hidden transition-all">
            <button @click="toggleStatExpand('bought')" class="w-full flex items-center justify-between p-5 hover:bg-emerald-50/50 transition-colors cursor-pointer focus:outline-none">
              <div class="flex items-center gap-4">
                <div class="w-12 h-12 rounded-xl bg-emerald-100 text-emerald-600 flex items-center justify-center shrink-0">
                  <Check class="w-6 h-6" />
                </div>
                <div class="text-left">
                  <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Total Bought</p>
                  <p class="text-[11px] text-slate-500 font-medium">Items successfully ordered</p>
                </div>
              </div>
              <div class="flex items-center gap-3">
                <Loader2 v-if="isLoadingAnalytics" class="w-4 h-4 animate-spin text-slate-400" />
                <p class="text-3xl font-black text-slate-900">{{ selectedStatsProduct.salesCount || 0 }}</p>
              </div>
            </button>
            <div v-if="expandedStat === 'bought' && !isLoadingAnalytics" class="p-5 pt-0 border-t border-slate-100 mt-2 bg-white">
              <p v-if="analyticsDetails.boughtUsers.length === 0" class="text-sm text-slate-400 text-center py-4 italic">No users have bought this yet.</p>
              <div v-else class="space-y-3 mt-3 max-h-48 overflow-y-auto">
                <div v-for="user in analyticsDetails.boughtUsers" :key="user._id" class="flex items-center gap-3 p-2 hover:bg-slate-50 rounded-xl transition-colors">
                  <img :src="user.image || 'https://via.placeholder.com/40'" class="w-8 h-8 rounded-full bg-slate-200 object-cover" />
                  <div>
                    <p class="text-sm font-bold text-slate-900 line-clamp-1">{{ user.fullName }}</p>
                    <p class="text-xs text-slate-500">{{ user.email }}</p>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

  </div>
</template>
