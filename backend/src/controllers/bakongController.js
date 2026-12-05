import { BakongKHQR, MerchantInfo } from 'bakong-khqr';
import QRCode from 'qrcode';
import axios from 'axios';
import Order from '../models/Order.js';
import Product from '../models/Product.js';

const LORNDAVID_API_BASE = 'https://lorndavid.online';
const BAKONG_NBC_API_URL = 'https://api-bakong.nbc.gov.kh/v1';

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
    try {
      const gatewayRes = await axios.post(
        `${LORNDAVID_API_BASE}/api/v1/khqr/generate`,
        {
          accountId: bakongAccount,
          merchantName: 'Next-Gen Shop',
          merchantCity: 'Phnom Penh',
          amount: parsedAmount,
          currency: 'USD',
          billNumber: orderId.toString(),
          storeLabel: 'Next-Gen Fashion',
        },
        {
          headers: {
            'Content-Type': 'application/json',
            Accept: 'application/json',
          },
          timeout: 5000,
        }
      );

      const data = gatewayRes.data;
      if (data && data.md5 && (data.qrString || data.qr)) {
        qrString = data.qrString || data.qr;
        md5 = data.md5;
        deeplink = data.deeplink || null;
        bakongScheme = data.bakongScheme || null;
        qrImageBase64 =
          data.qrImage ||
          (await QRCode.toDataURL(qrString, {
            width: 300,
            margin: 1,
            color: { dark: '#000000', light: '#ffffff' },
          }));
      }
    } catch (gatewayErr) {
      console.warn('[Bakong Gateway] Generate fallback to local SDK:', gatewayErr.response?.data || gatewayErr.message);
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
      qrImageBase64 = await QRCode.toDataURL(qrString, {
        width: 300,
        margin: 1,
        color: { dark: '#000000', light: '#ffffff' },
      });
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
    let checkData = null;

    // 1. Primary: GET https://lorndavid.online/api/v1/check/:md5
    try {
      const gatewayRes = await axios.get(
        `${LORNDAVID_API_BASE}/api/v1/check/${encodeURIComponent(cleanMd5)}`,
        {
          headers: { Accept: 'application/json' },
          timeout: 5000,
        }
      );
      checkData = gatewayRes.data;
    } catch (gatewayErr) {
      console.warn('[Bakong Gateway] Check error:', gatewayErr.response?.data || gatewayErr.message);

      // 2. Secondary fallback: NBC OpenAPI if BAKONG_TOKEN is configured
      const bakongToken = process.env.BAKONG_TOKEN;
      if (bakongToken) {
        const nbcRes = await axios.post(
          `${BAKONG_NBC_API_URL}/check_transaction_by_md5`,
          { md5: cleanMd5 },
          {
            headers: {
              Authorization: `Bearer ${bakongToken}`,
              'Content-Type': 'application/json',
            },
            timeout: 5000,
          }
        );
        checkData = nbcRes.data;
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
