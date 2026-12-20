import { BakongKHQR, MerchantInfo } from 'bakong-khqr';
import QRCode from 'qrcode';
import axios from 'axios';
import { HttpsProxyAgent } from 'https-proxy-agent';
import Order from '../models/Order.js';
import Product from '../models/Product.js';

const LORNDAVID_API_BASE = 'https://lorndavid.online';
const BAKONG_NBC_API_URL = 'https://api-bakong.nbc.gov.kh/v1';

// Static dedicated proxies to prevent Cloudflare / datacenter IP blocks on Vercel
const STATIC_PROXIES = [
  process.env.BAKONG_PROXY,
  'http://zjvnatap:ioo73nj265iy@45.38.107.97:6014',
  'http://zjvnatap:ioo73nj265iy@31.59.20.176:6754',
].filter(Boolean);

let proxyIndex = 0;

const getProxyAgent = () => {
  if (STATIC_PROXIES.length === 0) return null;
  const proxyUrl = STATIC_PROXIES[proxyIndex % STATIC_PROXIES.length];
  return new HttpsProxyAgent(proxyUrl);
};

const rotateProxy = () => {
  if (STATIC_PROXIES.length > 1) {
    proxyIndex = (proxyIndex + 1) % STATIC_PROXIES.length;
  }
};

const isJsonObject = (data) => data && typeof data === 'object' && !Array.isArray(data);

// Safe helper to call lorndavid.online with proxy + direct fallback
const callLorndavid = async (method, path, data = null) => {
  const url = `${LORNDAVID_API_BASE}${path}`;
  const baseOptions = {
    method,
    url,
    headers: {
      'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      Accept: 'application/json, text/plain, */*',
    },
    timeout: 2500,
  };

  if (data && (method === 'POST' || method === 'PUT')) {
    baseOptions.data = data;
    baseOptions.headers['Content-Type'] = 'application/json';
  }

  // 1. Try via rotating proxy (bypasses Vercel/AWS datacenter Cloudflare blocks)
  const agent = getProxyAgent();
  if (agent) {
    try {
      const res = await axios({ ...baseOptions, httpsAgent: agent, proxy: false });
      if (isJsonObject(res.data)) {
        return res.data;
      }
      rotateProxy();
    } catch (proxyErr) {
      console.warn('[Bakong Gateway] Proxy request failed:', proxyErr.message);
      rotateProxy();
    }
  }

  // 2. Fallback to direct request (works on localhost / residential IPs)
  try {
    const directRes = await axios(baseOptions);
    if (isJsonObject(directRes.data)) {
      return directRes.data;
    }
    console.warn('[Bakong Gateway] Non-JSON response received (possible Cloudflare challenge)');
  } catch (directErr) {
    console.warn('[Bakong Gateway] Direct request failed:', directErr.response?.status || directErr.message);
  }

  return null;
};

const safeQrDataUrl = async (qrText) => {
  try {
    return await QRCode.toDataURL(qrText, {
      width: 300,
      margin: 1,
      color: { dark: '#000000', light: '#ffffff' },
    });
  } catch (err) {
    console.warn('[Bakong KHQR] QRCode.toDataURL failed:', err.message);
    return null;
  }
};

// @desc    Generate Bakong KHQR via lorndavid.online Gateway v3.0.0 (with local SDK fallback)
// @route   POST /api/bakong/generate
// @access  Private
export const generateKHQR = async (req, res) => {
  const { orderId, amount } = req.body;

  if (!orderId || !amount || isNaN(amount) || Number(amount) <= 0) {
    return res.status(400).json({ message: 'Valid orderId and amount are required' });
  }

  const bakongAccount = process.env.BAKONG_ACCOUNT || 'sokpheak_vong@bkrt';
  const parsedAmount = Number(amount);

  try {
    const order = await Order.findById(orderId);
    if (!order) {
      return res.status(404).json({ message: `Order not found for id: ${orderId}` });
    }

    let qrString = null;
    let qrImageBase64 = null;
    let md5 = null;
    let deeplink = null;
    let bakongScheme = null;

    // 1. Primary: lorndavid.online Bakong KHQR Gateway API v3.0.0
    const data = await callLorndavid('POST', '/api/v1/khqr/generate', {
      accountId: bakongAccount,
      merchantName: 'Next-Gen Shop',
      merchantCity: 'Phnom Penh',
      amount: parsedAmount,
      currency: 'USD',
      billNumber: orderId.toString(),
      storeLabel: 'Next-Gen Fashion',
    });

    if (data && data.md5 && (data.qrString || data.qr)) {
      qrString = data.qrString || data.qr;
      md5 = data.md5;
      deeplink = data.deeplink || null;
      bakongScheme = data.bakongScheme || null;
      qrImageBase64 = data.qrImage || (await safeQrDataUrl(qrString));
    }

    // 2. Fallback: Local bakong-khqr SDK if gateway is unreachable
    if (!md5 || !qrString) {
      const expirationTimestamp = Date.now() + 15 * 60 * 1000;
      const info = new MerchantInfo(
        bakongAccount,
        'Next-Gen Shop',
        'Phnom Penh',
        'NEXTGEN001',
        'ABA Bank',
        {
          currency: 840,
          amount: parsedAmount,
          billNumber: orderId.toString(),
          storeLabel: 'Next-Gen Fashion',
          expirationTimestamp,
        }
      );

      const khqr = new BakongKHQR();
      const result = khqr.generateMerchant(info);

      if (!result || result.status?.code !== 0) {
        return res.status(500).json({
          message: result?.status?.message || 'Failed to generate KHQR',
          error: result?.status,
        });
      }

      qrString = result.data.qr;
      md5 = result.data.md5;
      qrImageBase64 = await safeQrDataUrl(qrString);
    }

    // Save md5 to the order for later payment verification
    order.md5 = md5;
    await order.save();

    return res.json({
      qrString,
      qrImage: qrImageBase64,
      md5,
      deeplink,
      bakongScheme,
      expireIn: 900,
    });
  } catch (error) {
    console.error('[Bakong KHQR] Generate Error:', error);
    return res.status(500).json({ message: error.message || 'Failed to generate KHQR', error: error.message });
  }
};

// @desc    Check Bakong Transaction Status by MD5 via lorndavid.online Gateway v3.0.0
// @route   POST /api/bakong/check
// @access  Private
export const checkTransaction = async (req, res) => {
  const { md5, orderId } = req.body;

  if (!md5 || typeof md5 !== 'string' || md5.trim().length < 16) {
    return res.status(400).json({ success: false, message: 'Valid MD5 hash is required' });
  }

  const cleanMd5 = md5.trim();

  try {
    // 1. Primary: GET https://lorndavid.online/api/v1/check/:md5 (via proxy + direct fallback)
    let checkData = await callLorndavid('GET', `/api/v1/check/${encodeURIComponent(cleanMd5)}`);

    // 2. Secondary fallback: NBC OpenAPI if lorndavid.online failed and BAKONG_TOKEN is configured
    if (!checkData && process.env.BAKONG_TOKEN) {
      try {
        const agent = getProxyAgent();
        const nbcOptions = {
          method: 'POST',
          url: `${BAKONG_NBC_API_URL}/check_transaction_by_md5`,
          headers: {
            Authorization: `Bearer ${process.env.BAKONG_TOKEN}`,
            'Content-Type': 'application/json',
          },
          data: { md5: cleanMd5 },
          timeout: 2500,
        };
        if (agent) {
          nbcOptions.httpsAgent = agent;
          nbcOptions.proxy = false;
        }
        const nbcRes = await axios(nbcOptions);
        if (isJsonObject(nbcRes.data)) {
          checkData = nbcRes.data;
        }
      } catch (nbcErr) {
        console.warn('[Bakong NBC] Fallback check error:', nbcErr.response?.data || nbcErr.message);
      }
    }

    // responseCode 0 = Confirmed payment on NBC ledger
    if (checkData && Number(checkData.responseCode) === 0 && checkData.data) {
      const txn = checkData.data;
      const order = await Order.findById(orderId);

      if (!order) {
        return res.status(404).json({ message: 'Order not found' });
      }

      // Idempotency guard: prevent duplicate stock deduction on concurrent polling
      if (order.isPaid) {
        return res.json({ success: true, message: 'Payment verified successfully' });
      }

      // Verify paid amount matches order total
      if (txn.amount !== undefined && Number(txn.amount) + 0.01 < Number(order.totalPrice)) {
        return res.status(400).json({
          success: false,
          message: `Paid amount ($${txn.amount}) is less than order total ($${order.totalPrice})`,
        });
      }

      order.isPaid = true;
      order.paidAt = Date.now();
      order.paymentResult = {
        id: txn.hash || cleanMd5,
        status: 'SUCCESS',
      };

      for (const item of order.orderItems) {
        const product = await Product.findById(item.product);
        if (product) {
          const cColor = item.color || (product.colors && product.colors[0]);
          const cSize = item.size || (product.sizes && product.sizes[0]);

          if (cColor && product.colorVariants) {
            const variant = product.colorVariants.find((v) => v.color.toLowerCase() === cColor.toLowerCase());
            if (variant) {
              if (variant.sizeVariants && cSize) {
                const sv = variant.sizeVariants.find((s) => s.size === cSize);
                if (sv) sv.stock = Math.max(0, sv.stock - item.qty);
              } else if (variant.stock !== undefined) {
                variant.stock = Math.max(0, variant.stock - item.qty);
              }
            }
          }

          product.stock = Math.max(0, product.stock - item.qty);

          if (product.colorVariants && product.colorVariants.length > 0) {
            product.stock = product.colorVariants.reduce((total, v) => {
              if (v.sizeVariants && v.sizeVariants.length > 0) {
                return total + v.sizeVariants.reduce((s, sv) => s + (Number(sv.stock) || 0), 0);
              }
              return total + (Number(v.stock) || 0);
            }, 0);
          }

          await product.save();
          import('../events/systemEvents.js').then(({ systemEvents }) => systemEvents.emit('product_updated', product));
        }
      }

      await order.save();
      return res.json({ success: true, message: 'Payment verified successfully' });
    }

    // responseCode 1 = Pending / not yet paid — return 200 with success: false so frontend keeps polling
    return res.json({ success: false, message: 'Payment not confirmed yet' });
  } catch (error) {
    console.error('Bakong Check Error:', error.response?.data || error.message);
    return res.status(500).json({ message: 'Server Error', error: error.message });
  }
};
