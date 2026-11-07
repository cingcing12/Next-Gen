# Next-Gen Frontend (Standalone & Offline Mode)

This is a standalone, client-only edition of the **Next-Gen** fashion e-commerce web application.

> **Zero Backend & Zero Database Required**  
> All features run 100% locally in your web browser using a rich mock API and `localStorage` persistence.

---

## 🚀 Quick Start

1. Open your terminal in this directory:
   ```bash
   cd frontend-standalone
   ```

2. Start the local development server:
   ```bash
   npm run dev
   ```

3. Open your browser at:
   ```
   http://localhost:5174
   ```

*(Runs on port 5174 by default so it never conflicts with the original full-stack frontend on port 5173).*

---

## 🔑 Demo Accounts (One-Click Available)

You can log in directly using the quick buttons or manually:

| Role | Email | Password | Access |
| :--- | :--- | :--- | :--- |
| **Administrator** | `admin@nextgen.com` | `admin123` | Full Admin Dashboard, Product Manager, Categories, Orders, Users, Shipping, Content |
| **Customer** | `user@nextgen.com` | `user123` | Shop, Cart, Wishlist, Checkout with Bakong KHQR, Profile & Order History |

*(Any email/password will also create a new test session automatically).*

---

## ✨ Features Working Locally

### 1. Storefront & Customer Experience
- **Home Page**: Hero carousel with smooth transitions, promotional banners, featured categories, and trending products.
- **Shop Catalog**: Filter by category, subcategory, price range, color, size, sort by popularity or price, and search products.
- **Product Details**: Multi-angle image galleries, color selection with dynamic image switching, size selectors, live stock indicators, and customer reviews.
- **Interactive Cart**: Slide-out cart drawer, quantity modifiers, stock boundary checks, coupon input, and price computation.
- **Wishlist**: Save favorite items, remove items, or move them directly into your cart.
- **Checkout & Payment**: Complete checkout form with live province shipping selector, Bakong KHQR dynamic QR generation, auto-payment verification simulation, and celebration confetti animation.
- **Customer Profile**: Personal details, shipping address, avatar updates, and live order tracking with status indicators.

### 2. Complete Administrator Portal (`/admin`)
- **Dashboard**: Key performance indicators (Revenue, Total Orders, Products, Users), interactive analytics tabs, and recent order stream.
- **Product Manager**: Full CRUD for products, color/size variant builder, stock tracking, and **local image upload** (converts images to instant Base64 preview without needing Cloudinary).
- **Category Manager**: Add, edit, or remove categories and subcategories.
- **Order Manager**: View all orders, filter by paid/delivered status, and toggle delivery or payment statuses.
- **User Manager**: Search users, toggle block/unblock status, and manage accounts.
- **Shipping Manager**: Configure delivery providers (Vireak Buntham, J&T Express, etc.), prices, and estimated days.
- **Content Manager**: Customize hero slider images, titles, promotional announcements, and About Us information.

### 3. Floating Standalone Helper Widget
- Look at the bottom-right corner for the **Standalone Mode** widget:
  - ⚡ **1-Click Admin Switch**: Instantly switch to the Administrator role and open the Admin panel.
  - 👤 **1-Click Customer Switch**: Switch to customer view to test the shop and checkout.
  - 🔄 **Reset Demo Data**: Easily restore original sample products and orders if you want a fresh start.

---

## 🛠️ Architecture

- **Framework**: Vue 3 (Composition API `<script setup>`)
- **Build Tool**: Vite
- **Styling**: Tailwind CSS v4
- **State Management**: Pinia
- **Routing**: Vue Router 4
- **Icons**: Lucide Vue Next
- **Mock Layer**: Client-side Axios interceptor & LocalStorage repository (`src/mock/mockService.js` and `src/api/axios.js`)
- **Real-Time Simulation**: Mock Server-Sent Events (SSE) dispatcher (`src/mock/mockEventSource.js`)
