# MIDTERM 1 – PROJECT PLANNING & DESIGN REPORT
## Project Name: Next-Gen Streetwear (E-Commerce Web Application)

---

## 1. Business Strategy & Profile

### 1.1 Business / Shop Name
- **Official Brand Name:** **Next-Gen Streetwear** (Next-Gen Fashion)
- **Tagline:** *Redefine Your Style — Contemporary Streetwear for the Next Generation.*
- **Brand Identity:** High-energy, minimalist, and urban streetwear aesthetic combining international contemporary apparel cuts with local accessibility in Cambodia.

### 1.2 Business Idea
The rise of digital culture, social media platforms (TikTok, Instagram, Telegram), and youth lifestyle trends in Cambodia has fueled exponential demand for modern streetwear, oversized silhouettes, and statement casual fashion. However, young Cambodian shoppers frequently face barriers such as:
1. Long waiting periods and expensive shipping from overseas retail websites.
2. Complicated cross-border payment barriers.
3. Lack of mobile-first shopping experiences optimized for smartphones and instant QR banking.

**Next-Gen Streetwear** solves these challenges by providing a fast, curated, client-first digital storefront offering curated streetwear pieces, instant **Bakong KHQR** zero-fee payment, local courier delivery options, and an interactive customer experience.

### 1.3 Products & Services

#### A. Core Product Lines
| Category | Subcategories | Sample Products & Highlights |
| :--- | :--- | :--- |
| **Clothing** | T-Shirts, Shirts, Jeans, Pants, Jackets, Hoodies | Heavyweight 100% organic cotton boxy tees, oversized streetwear fleece hoodies, tactical cargo pants, relaxed denim jackets. |
| **Footwear** | Sneakers, Boots, Loafers, Sandals | Chunky vulcanized street sneakers, chelsea boots, daily platform loafers. |
| **Accessories** | Watches, Bags, Belts, Sunglasses, Hats | Crossbody tactical messenger bags, industrial webbing belts, UV400 street sunglasses, embroidered bucket hats. |
| **Sportswear** | Gym Wear, Running Shorts, Tracksuits | Breathable performance tees, double-layer athletic training shorts, modern tracksuits. |

#### B. Value-Added Digital Services
- **Multi-Angle & Variant Switching:** Customers can preview high-resolution images corresponding to specific colorways and sizing options.
- **Live Stock & Cart Indicator:** Real-time visibility of remaining units and active cart engagement.
- **Instant Bakong KHQR Checkout:** One-scan mobile payment compatible with ABA Mobile, ACLEDA, Wing, and all Bakong member apps.
- **Interactive Review & Rating System:** Customer feedback, verified buyer badges, and community reaction votes.
- **Order Tracking & Digital Invoices:** Transparent tracking statuses (*Pending*, *Processing*, *Shipped*, *Delivered*).

### 1.4 Target Customer
- **Primary Demographics:** Gen Z and Millennials aged **16 to 35** residing in urban hubs across Cambodia (Phnom Penh, Siem Reap, Battambang, Sihanoukville).
- **Customer Persona:** Fashion-forward students, young professionals, content creators, and streetwear enthusiasts who value style, comfort, quick digital transactions, and mobile-first shopping.
- **Shopping Behavior:** Heavy mobile phone usage, active on Telegram, preference for visual product presentations, and high reliance on instant QR-code banking over cash or credit cards.

### 1.5 E-Commerce Business Model
- **Model Type:** **B2C (Business-to-Consumer)** Retail E-Commerce.
- **Revenue Model:** Direct product sales margins, limited-edition capsule drops, and promotional seasonal bundles.
- **Fulfillment Model:** Local inventory management coupled with nationwide delivery partnerships (Vireak Buntham Express, J&T Express).

---

## 2. System Planning

### 2.1 System Requirements

#### A. Functional Requirements
1. **Catalog & Search:**
   - Multi-attribute filtering (by Category, Subcategory, Price Range, Color, Size, and Availability).
   - Fast debounced search bar with keyword matching against titles and descriptions.
   - Sorting by Price (Low to High, High to Low), Newest Arrivals, and Popularity.
2. **Product Detail Page (PDP):**
   - High-definition image carousel with zoom and thumbnail switching.
   - Dynamic variant selector (Color swatches and Size buttons with live stock boundaries).
   - Customer review submission with star ratings and comment verification.
3. **Shopping Cart & Wishlist:**
   - Off-canvas slide-out shopping cart drawer and full cart review page.
   - Live quantity increment/decrement with stock boundary enforcement.
   - One-click wishlist toggling with local persistence and cart migration.
4. **Checkout & Payment:**
   - Streamlined multi-step checkout form with automatic phone and Telegram handle validation.
   - Dynamic delivery method selection with automatic shipping cost calculation.
   - Real-time generation of Bakong KHQR code with 5-minute countdown expiration and automatic payment confirmation.
5. **Customer Account Portal:**
   - Customer profile details with avatar upload and shipping address presets.
   - Order history stream displaying itemized receipts, timestamps, and status timelines.
6. **Administrator Portal (`/admin`):**
   - Role-guarded dashboard with KPI performance metric cards (Total Revenue, Orders, Products, Users).
   - Product Manager: Full CRUD, multi-image upload with client-side canvas compression, and color/size variant builder.
   - Category Manager: Add/Edit/Delete categories and subcategory tags.
   - Order Manager: Status transitions (*Pending* $\rightarrow$ *Processing* $\rightarrow$ *Shipped* $\rightarrow$ *Delivered*) and payment verification.
   - User Manager: Search users, view activity, and toggle block/unblock statuses.
   - Shipping Manager: Configure delivery partners, flat rates, and delivery timeframes.
   - Content Manager: Update hero sliders, announcement banners, and about-shop copy.

#### B. Non-Functional Requirements
- **Performance:** Sub-second client-side route transitions using Vue Router 4 and Vite chunk code-splitting.
- **Offline / Standalone Capability:** 100% operational without external servers or databases through a specialized mock API adapter and `localStorage` persistence layer.
- **Responsiveness:** Fluid mobile-first UI designed using Tailwind CSS v4, supporting iOS, Android, tablets, and wide desktop displays.
- **Data Integrity:** Graceful `localStorage` quota safeguards utilizing HTML5 canvas compression for images (max 1200px, 82% quality).
- **Usability:** Accessible touch targets ($\ge 44\text{px}$), visual status pills, confetti celebrations upon order success, and clear confirmation modals.

### 2.2 User Roles & Permissions

```mermaid
graph TD
    User([Platform Users]) --> Guest[Guest / Visitor]
    User --> Customer[Registered Customer]
    User --> Admin[Administrator]

    Guest --> G1[Browse Catalog & Categories]
    Guest --> G2[Search & Filter Products]
    Guest --> G3[Add to Cart & Local Storage]
    Guest --> G4[Sign In / Register]

    Customer --> C1[All Guest Capabilities]
    Customer --> C2[Manage Wishlist]
    Customer --> C3[Express Checkout & KHQR Payment]
    Customer --> C4[View Order History & Status]
    Customer --> C5[Update Profile & Avatar]

    Admin --> A1[Role-Guarded /admin Access]
    Admin --> A2[Monitor Dashboard KPI Analytics]
    Admin --> A3[Full Product & Variant CRUD]
    Admin --> A4[Category & Tag Management]
    Admin --> A5[Order Processing & Delivery Toggles]
    Admin --> A6[User Account Moderation & Blocking]
    Admin --> A7[Shipping Rates & Banner Content Control]
```

### 2.3 Main Business Process Flow

```mermaid
flowchart TD
    Start([Customer Visits Next-Gen]) --> Browse[Browse & Search Products]
    Browse --> Select[Select Color, Size & Quantity]
    Select --> AddCart[Add to Shopping Cart]
    AddCart --> CartDecision{Proceed to Checkout?}
    CartDecision -- No --> Browse
    CartDecision -- Yes --> AuthCheck{Logged In?}
    AuthCheck -- No --> Login[Sign In / Quick Demo Login]
    Login --> Checkout[Fill Shipping & Select Courier]
    AuthCheck -- Yes --> Checkout
    Checkout --> GenQR[Generate Dynamic Bakong KHQR]
    GenQR --> Scan[Customer Scans with Mobile Banking App]
    Scan --> VerifyPay{Payment Verified?}
    VerifyPay -- Expired --> Retry[Regenerate Payment QR]
    Retry --> GenQR
    VerifyPay -- Success --> OrderSuccess[Order Confirmed & Confetti Celebration]
    OrderSuccess --> AdminNotify[Admin Receives Order Notification]
    AdminNotify --> Pack[Store Packs & Dispatches with Courier]
    Pack --> Delivered([Customer Receives Streetwear Delivery])
```

### 2.4 Customer User Flow

```mermaid
sequenceDiagram
    autonumber
    actor C as Customer
    participant UI as Next-Gen Storefront
    participant Cart as Pinia Cart Store
    participant Mock as Mock API & LocalDB
    actor A as Store Administrator

    C->>UI: Selects Product & Chooses "Black / XL"
    UI->>Cart: addToCart(product, qty, variant)
    Cart-->>UI: Update Cart Badge Count
    C->>UI: Clicks "Checkout"
    UI->>Mock: POST /orders (Order Payload)
    Mock-->>UI: Return Order Object (#order_XXXX)
    UI->>Mock: POST /bakong/generate (orderId, amount)
    Mock-->>UI: Return KHQR Data URL & md5
    UI->>C: Displays Bakong KHQR with 5-minute Timer
    Note over C,UI: Customer scans QR using ABA or Bakong App
    UI->>Mock: Polling POST /bakong/check (orderId, md5)
    Mock-->>UI: Payment Verified = TRUE
    UI->>Cart: clearCart()
    UI->>C: Displays Order Success Confetti & Receipt
    A->>Mock: GET /orders (Admin Portal)
    Mock-->>A: Order listed as "Paid: Yes | Delivery: Processing"
    A->>Mock: PUT /orders/:id/deliver
    Mock-->>A: Status updated to "Delivered"
```

### 2.5 Website Sitemap Architecture

```mermaid
graph TD
    Root[Next-Gen E-Commerce Platform]

    Root --> Public[Public Storefront]
    Public --> Home["/ (Home Page & Hero Slider)"]
    Public --> Shop["/shop (Catalog & Filters)"]
    Public --> ShopCat["/shop/:category (Category View)"]
    Public --> ShopSub["/shop/:category/:subCategory (Subcategory View)"]
    Public --> Prod["/product/:id (Product Detail Page)"]
    Public --> About["/about (Brand Story & Values)"]
    Public --> Contact["/contact (Support & Location)"]

    Root --> Auth["Authentication"]
    Auth --> Login["/login (Customer Login)"]
    Auth --> Register["/register (Customer Registration)"]
    Auth --> AdminLogin["/admin/login (Admin Secure Portal)"]

    Root --> Account["Customer Account (Auth Required)"]
    Account --> Profile["/profile (Profile Settings & Order History)"]
    Account --> Wishlist["/wishlist (Saved Favorites)"]
    Account --> Checkout["/checkout (Shipping & Bakong KHQR)"]

    Root --> AdminPanel["Admin Management Portal (/admin - Admin Role Required)"]
    AdminPanel --> Dashboard["/admin (KPI Dashboard & Analytics)"]
    AdminPanel --> AdminProducts["/admin/products (Product & Variant Manager)"]
    AdminPanel --> AdminCategories["/admin/categories (Category & Tag Manager)"]
    AdminPanel --> AdminOrders["/admin/orders (Order Processing & Statuses)"]
    AdminPanel --> AdminUsers["/admin/users (Customer Directory & Moderation)"]
    AdminPanel --> AdminShipping["/admin/shipping (Couriers & Rates)"]
    AdminPanel --> AdminContent["/admin/content (Banners & Shop Content)"]
```

---

## 3. UI Front-End E-Commerce Specifications

### 3.1 Products & Categories (`/shop`)
- **Layout:** Responsive 4-column product grid on desktop, 2-column grid on mobile devices.
- **Interactive Badges:** Visual tags indicating discounts (`-10%`), popularity status (`Trending`), or stock alerts (`Low Stock`).
- **Filter Controls:**
  - Category selector chips (Clothing, Footwear, Accessories, Sportswear).
  - Subcategory pills dynamically updated based on the active parent category.
  - Price slider filter ($0 to $200).
  - Color selector dots and size chips (S, M, L, XL, etc.).
- **Sort Dropdown:** Sort by Price: Low to High, Price: High to Low, Best Rating, and Newest Arrivals.

### 3.2 Product Details Page (`/product/:id`)
- **Image Gallery:** Multi-image thumbnails with instant view switching and responsive aspect-ratio containment.
- **Variant Selector:** Interactive color swatches that synchronize the displayed image gallery and size buttons that automatically validate current stock inventory.
- **Engagement Bar:** Add to Wishlist, Share, and Live Cart Count indicator showing how many active shoppers have added this item.
- **Customer Reviews:** Star rating breakdown, verified buyer badges, customer comments, and submission form.

### 3.3 Search System
- **Real-Time Search Bar:** Embedded directly in the navigation bar with instant dropdown search preview.
- **Debounced Input:** 250ms input debounce prevents unnecessary re-rendering while typing.
- **Search Scope:** Matches product titles, categories, subcategories, and descriptive keywords.

### 3.4 Shopping Cart Drawer & Page
- **Drawer Interaction:** Smooth right slide-out panel accessible from any page without breaking the customer's navigation state.
- **Item Cards:** Product thumbnail, variant details (Color & Size), unit price, subtotal, and quantity modifier buttons (`+` / `-`).
- **Free Delivery Progress Indicator:** Progress bar illustrating remaining amount needed to qualify for free nationwide delivery.
- **Checkout CTA:** Direct button transitioning customers to the checkout route.

### 3.5 Checkout & Payment Flow (`/checkout`)
- **Step 1 — Shipping Details:**
  - Full Name, Phone Number, and Telegram Username (@handle) inputs.
  - Full street address and optional Google Maps pin link.
  - Delivery Partner Selector (Vireak Buntham, J&T Express) with calculated delivery fees.
- **Step 2 — Bakong KHQR Payment:**
  - High-resolution Bakong KHQR Code with Bakong official logo emblem.
  - Real-time 5-minute countdown clock.
  - Live background payment polling simulation with instant celebration confetti on completion.

### 3.6 Customer Authentication & Profiles
- **Authentication Pages:** Dual-tab Login and Register interfaces with quick demo one-click credentials (`admin@nextgen.com` and `user@nextgen.com`).
- **Customer Profile (`/profile`):**
  - Personal information editor with instant local avatar photo uploads.
  - Order tracking cards displaying invoice numbers, items purchased, totals, and delivery progression status.

### 3.7 Order Timeline & Invoices
- **Order Tracking:** Visual progression stepper:
  $$\text{Order Placed} \longrightarrow \text{Paid} \longrightarrow \text{Courier Dispatched} \longrightarrow \text{Delivered}$$
- **Itemized Invoice:** Breakdown of item subtotals, shipping fee, discounts, and total paid.

---

## 4. Database Design (Relational & Standalone Schema)

### 4.1 Database Tables & Fields Specification

#### Table 1: `Users`
Stores account profiles, credentials, role permissions, and user wishlists.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Unique user identifier (e.g. `user_101`) |
| `fullName` | VARCHAR(100) | | No | Customer's full name |
| `email` | VARCHAR(120) | | No | Unique email address (indexed for login) |
| `password` | VARCHAR(255) | | No | Encrypted or mock-hashed password |
| `role` | ENUM('user', 'admin') | | No | Access role (`admin` unlocks `/admin`) |
| `phone` | VARCHAR(25) | | Yes | Contact phone number |
| `address` | TEXT | | Yes | Default shipping address |
| `location` | VARCHAR(255) | | Yes | City / Province or Google Maps link |
| `telegramUsername` | VARCHAR(50) | | Yes | Telegram handle for order notifications |
| `image` | TEXT | | Yes | Avatar image URL or Base64 data string |
| `isBlocked` | BOOLEAN | | No | Moderation flag (default: `false`) |
| `wishlist` | JSON / ARRAY | | Yes | Array of product IDs saved by user |
| `createdAt` | DATETIME | | No | Account registration timestamp |

---

#### Table 2: `Categories`
Defines top-level product classifications and nested subcategories.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Unique category identifier (e.g. `cat_clothing`) |
| `name` | VARCHAR(80) | | No | Category name (e.g. `Clothing`, `Footwear`) |
| `subcategories` | JSON / ARRAY | | No | Array of subcategory names (`T-Shirts`, `Jackets`) |
| `createdAt` | DATETIME | | No | Creation timestamp |

---

#### Table 3: `Products`
Stores complete product specifications, pricing, stock, and variant configurations.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Unique product ID (e.g. `prod_1`) |
| `name` | VARCHAR(150) | | No | Product title |
| `description` | TEXT | | No | In-depth product description and fabric details |
| `images` | JSON / ARRAY | | No | Array of high-resolution image URLs |
| `category_id` | VARCHAR(36) | **FK** | No | References `Categories._id` |
| `subCategory` | VARCHAR(80) | | Yes | Specific subcategory (e.g. `Hoodies`) |
| `price` | DECIMAL(10,2) | | No | Base retail selling price in USD |
| `discount` | DECIMAL(5,2) | | Yes | Discount percentage (e.g. `10.00`) |
| `stock` | INT | | No | Total available physical inventory |
| `sizes` | JSON / ARRAY | | No | Array of available size tags (`['S', 'M', 'L']`) |
| `colors` | JSON / ARRAY | | No | Array of available color tags (`['Black', 'White']`) |
| `colorVariants` | JSON | | Yes | Nested color-specific images and size-stock mapping |
| `rating` | DECIMAL(3,2) | | No | Average review score (0.00 to 5.00) |
| `numReviews` | INT | | No | Total number of submitted reviews |
| `likes` | INT | | No | Total customer likes / hearts |
| `isPublished` | BOOLEAN | | No | Storefront visibility toggle |
| `cartCount` | INT | | No | Current number of active cart placements |
| `wishlistCount` | INT | | No | Current number of customer wishlist saves |
| `salesCount` | INT | | No | Total units successfully sold |
| `createdAt` | DATETIME | | No | Product catalog listing date |

---

#### Table 4: `Reviews`
Contains individual customer ratings and feedback for products.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Unique review identifier |
| `product_id` | VARCHAR(36) | **FK** | No | References `Products._id` |
| `user_id` | VARCHAR(36) | **FK** | Yes | References `Users._id` |
| `name` | VARCHAR(100) | | No | Reviewer display name |
| `rating` | INT | | No | Rating score between 1 and 5 |
| `comment` | TEXT | | No | Detailed customer written feedback |
| `createdAt` | DATETIME | | No | Review submission timestamp |

---

#### Table 5: `ShippingMethods`
Configures delivery providers, rates, and estimated delivery durations.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Unique shipping method ID |
| `name` | VARCHAR(80) | | No | Provider name (e.g. `Vireak Buntham Express`) |
| `description` | VARCHAR(255) | | Yes | Delivery summary (e.g. `Phnom Penh & Nationwide`) |
| `price` | DECIMAL(8,2) | | No | Shipping rate in USD |
| `estimatedDays` | VARCHAR(50) | | Yes | Delivery timeframe (e.g. `1 - 2 Business Days`) |
| `icon` | VARCHAR(10) | | Yes | Emoji or icon identifier (e.g. `🚚`) |
| `isActive` | BOOLEAN | | No | Status toggle for checkout display |

---

#### Table 6: `Orders`
Records customer order transactions, payment states, and delivery status.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Order number (e.g. `order_1001`) |
| `user_id` | VARCHAR(36) | **FK** | No | References `Users._id` |
| `shipping_id` | VARCHAR(36) | **FK** | Yes | References `ShippingMethods._id` |
| `itemsPrice` | DECIMAL(10,2) | | No | Subtotal of all ordered items |
| `shippingPrice` | DECIMAL(8,2) | | No | Applied delivery fee |
| `totalPrice` | DECIMAL(10,2) | | No | Final billed amount in USD |
| `isPaid` | BOOLEAN | | No | Payment status flag (`true` / `false`) |
| `paidAt` | DATETIME | | Yes | Timestamp of verified Bakong KHQR payment |
| `isDelivered` | BOOLEAN | | No | Delivery fulfillment status flag |
| `deliveredAt` | DATETIME | | Yes | Timestamp of package delivery confirmation |
| `paymentMethod` | VARCHAR(50) | | No | Payment type (default: `bakong`) |
| `deliveryCompany` | VARCHAR(80) | | Yes | Selected courier name |
| `shippingAddress` | JSON | | No | Snapshot of customer name, phone, and address |
| `createdAt` | DATETIME | | No | Order creation timestamp |

---

#### Table 7: `OrderItems`
Line items linked to a specific parent order.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Unique line item identifier |
| `order_id` | VARCHAR(36) | **FK** | No | References `Orders._id` |
| `product_id` | VARCHAR(36) | **FK** | No | References `Products._id` |
| `name` | VARCHAR(150) | | No | Snapshot of product title at purchase |
| `qty` | INT | | No | Quantity purchased |
| `image` | TEXT | | Yes | Snapshot of product thumbnail |
| `price` | DECIMAL(10,2) | | No | Unit price charged |
| `color` | VARCHAR(50) | | Yes | Selected color variant |
| `size` | VARCHAR(20) | | Yes | Selected size variant |

---

#### Table 8: `SystemConfig`
Stores store-wide homepage slider banners, announcement text, and About Us copy.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Single config document ID |
| `homeSlider` | JSON | | No | Array of carousel slides (image, title, description) |
| `featuredProducts` | JSON / ARRAY | | Yes | Array of featured product IDs for home page |
| `aboutShop` | JSON | | Yes | About shop title, description, and banner image |
| `aboutPage` | JSON | | Yes | Full about page company values and milestones |
| `announcementBanner` | VARCHAR(255) | | Yes | Top promotion bar headline |

---

#### Table 9: `Notifications`
Stores real-time system and order notifications for customers and administrators.
| Field Name | Data Type | Key | Nullable | Description |
| :--- | :--- | :---: | :---: | :--- |
| `_id` | VARCHAR(36) | **PK** | No | Notification ID |
| `user_id` | VARCHAR(36) | **FK** | Yes | Target user ID (or null for all admins) |
| `type` | VARCHAR(40) | | No | Notification type (e.g. `order`, `system`) |
| `title` | VARCHAR(100) | | No | Notification headline |
| `message` | TEXT | | No | Notification body text |
| `isRead` | BOOLEAN | | No | Read status flag |
| `createdAt` | DATETIME | | No | Dispatch timestamp |

---

### 4.2 Entity Relationship Mapping (Cardinality)

| From Table | To Table | Relationship | Cardinality | Explanation |
| :--- | :--- | :---: | :---: | :--- |
| **Users** | **Orders** | One-to-Many | `1 : N` | One customer can place multiple orders over time. |
| **Users** | **Reviews** | One-to-Many | `1 : N` | One customer can write reviews for multiple products. |
| **Categories** | **Products** | One-to-Many | `1 : N` | One category contains many individual streetwear products. |
| **Products** | **Reviews** | One-to-Many | `1 : N` | One product accumulates many reviews from different customers. |
| **Orders** | **OrderItems** | One-to-Many | `1 : N` | One order receipt contains one or more line item records. |
| **Products** | **OrderItems** | One-to-Many | `1 : N` | One product can be referenced across multiple order receipts. |
| **ShippingMethods**| **Orders** | One-to-Many | `1 : N` | One shipping method is utilized across multiple customer orders. |
| **Users** | **Products** | Many-to-Many | `N : M` | Many users can add many products to their personal wishlists. |

---

### 4.3 Full Database Entity-Relationship Diagram (ERD)

```mermaid
erDiagram
    USERS ||--o{ ORDERS : "places"
    USERS ||--o{ REVIEWS : "writes"
    USERS ||--o{ NOTIFICATIONS : "receives"
    CATEGORIES ||--o{ PRODUCTS : "classifies"
    PRODUCTS ||--o{ REVIEWS : "receives"
    PRODUCTS ||--o{ ORDER_ITEMS : "referenced_in"
    ORDERS ||--|{ ORDER_ITEMS : "contains"
    SHIPPING_METHODS ||--o{ ORDERS : "fulfills"

    USERS {
        string _id PK "Unique User ID"
        string fullName "Customer Name"
        string email "Unique Login Email"
        string password "Hashed Password"
        string role "user / admin"
        string phone "Phone Number"
        string address "Delivery Address"
        string telegramUsername "Telegram Handle"
        string image "Avatar URL"
        boolean isBlocked "Suspension Flag"
        datetime createdAt "Created Date"
    }

    CATEGORIES {
        string _id PK "Category ID"
        string name "Category Name"
        array subcategories "Subcategory Names"
        datetime createdAt "Created Date"
    }

    PRODUCTS {
        string _id PK "Product ID"
        string name "Product Title"
        string description "Description"
        string category_id FK "References CATEGORIES._id"
        string subCategory "Subcategory Tag"
        decimal price "Retail Price"
        decimal discount "Discount %"
        int stock "Available Stock"
        decimal rating "Average Rating"
        int numReviews "Review Count"
        boolean isPublished "Store Visibility"
        int cartCount "Active Cart Adds"
        int wishlistCount "Wishlist Saves"
        int salesCount "Total Sales"
        datetime createdAt "Listing Date"
    }

    REVIEWS {
        string _id PK "Review ID"
        string product_id FK "References PRODUCTS._id"
        string user_id FK "References USERS._id"
        string name "Reviewer Name"
        int rating "Star Rating 1-5"
        string comment "Review Text"
        datetime createdAt "Created Date"
    }

    SHIPPING_METHODS {
        string _id PK "Shipping ID"
        string name "Courier Name"
        string description "Description"
        decimal price "Delivery Rate"
        string estimatedDays "Delivery Timeline"
        string icon "Display Emoji"
        boolean isActive "Enabled Status"
    }

    ORDERS {
        string _id PK "Order Number"
        string user_id FK "References USERS._id"
        string shipping_id FK "References SHIPPING_METHODS._id"
        decimal itemsPrice "Items Subtotal"
        decimal shippingPrice "Shipping Rate"
        decimal totalPrice "Final Amount"
        boolean isPaid "Payment Status"
        datetime paidAt "Paid Timestamp"
        boolean isDelivered "Fulfillment Status"
        datetime deliveredAt "Delivered Timestamp"
        string paymentMethod "bakong"
        string deliveryCompany "Courier"
        datetime createdAt "Order Date"
    }

    ORDER_ITEMS {
        string _id PK "Item ID"
        string order_id FK "References ORDERS._id"
        string product_id FK "References PRODUCTS._id"
        string name "Item Name"
        int qty "Quantity"
        decimal price "Charged Price"
        string color "Variant Color"
        string size "Variant Size"
    }

    NOTIFICATIONS {
        string _id PK "Notification ID"
        string user_id FK "Target User"
        string type "order / system"
        string title "Headline"
        string message "Body Text"
        boolean isRead "Read Flag"
        datetime createdAt "Timestamp"
    }

    SYSTEM_CONFIG {
        string _id PK "Config ID"
        json homeSlider "Carousel Slides"
        array featuredProducts "Product IDs"
        json aboutShop "Store Bio"
        string announcementBanner "Headline"
    }
```

---

## 5. Technology Stack & Implementation Details

| Component | Selected Technology | Technical Rationale & Role |
| :--- | :--- | :--- |
| **Frontend Framework** | **Vue 3** (`<script setup>` Composition API) | Modern, high-performance reactive framework with clean state encapsulation. |
| **Build Tool** | **Vite 8** | Lightning-fast Hot Module Replacement (HMR) and optimized rollup production bundles. |
| **Styling & Design** | **Tailwind CSS v4** | Utility-first responsive styling, dark glassmorphic cards, gradients, and fluid typography. |
| **State Management** | **Pinia 4** | Type-safe, modular stores (`auth`, `cart`, `category`, `product`, `order`, `shipping`, `ui`). |
| **Routing** | **Vue Router 4** | Single-page application navigation with HTML5 history mode and role-based navigation guards. |
| **Icons & Media** | **Lucide Vue Next** | Clean, lightweight SVG iconography across storefront and admin dashboard. |
| **Carousels & Sliders**| **Swiper 14** | Touch-friendly hero and promotional image galleries with hardware acceleration. |
| **Persistence & Database**| **Mock Layer + LocalStorage** | Full relational mock repository (`mockService.js` and `initialData.js`) offering 100% offline data persistence without external database servers. |
| **Real-time Event Simulation**| **Mock Server-Sent Events (SSE)** | `mockEventSource.js` simulates live background inventory and order notifications across browser tabs. |
| **Hosting & CI/CD** | **GitHub Pages + Actions** | Automated CI/CD pipeline defined in `.github/workflows/deploy.yml` deploying directly to `https://cingcing12.github.io/Next-Gen/`. |

---

## 6. Summary for Midterm Submission

1. **Business Scope:** Next-Gen Streetwear is a modern B2C retail fashion storefront addressing youth fashion demand in Cambodia through curated streetwear apparel and native Bakong KHQR checkout.
2. **System Planning:** Features multi-level category navigation, interactive variant selection, persistent cart/wishlist stores, streamlined checkout, and an executive administration portal (`/admin`).
3. **Database Architecture:** Modeled across **9 core entity tables** with explicit Primary Keys (PK), Foreign Keys (FK), and relational cardinalities (1:1, 1:N, N:M), visualized in a complete Entity-Relationship Diagram (ERD).
4. **Implementation:** Fully implemented as an offline-capable, standalone client-side web application deployed and accessible directly via GitHub Pages.

