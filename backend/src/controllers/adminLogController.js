import jwt from 'jsonwebtoken';
import AdminLog from '../models/AdminLog.js';
import User from '../models/User.js';
import { systemEvents } from '../events/systemEvents.js';

/**
 * Persist an admin audit log entry and broadcast it via SSE.
 */
export const recordAdminLog = async ({
  req,
  action,
  resource,
  targetId = '',
  targetLabel = '',
  summary,
  details = null,
}) => {
  try {
    if (!req?.user || req.user.role !== 'admin') return null;

    const forwarded = req.headers['x-forwarded-for'];
    const rawIp = Array.isArray(forwarded)
      ? forwarded[0]
      : (forwarded || req.ip || req.socket?.remoteAddress || '');
    const ip = String(rawIp).split(',')[0].trim();

    const doc = await AdminLog.create({
      admin: req.user._id,
      adminName: req.user.fullName || 'Admin',
      adminEmail: req.user.email || '',
      action,
      resource,
      targetId: targetId ? String(targetId) : '',
      targetLabel: targetLabel ? String(targetLabel) : '',
      summary,
      details,
      ip,
    });

    const populated = await AdminLog.findById(doc._id).populate(
      'admin',
      'fullName email image'
    );
    systemEvents.emit('admin_log_created', populated || doc);
    return populated || doc;
  } catch (err) {
    console.error('recordAdminLog error:', err.message);
    return null;
  }
};

// @desc    SSE stream for real-time admin activity logs
// @route   GET /api/admin-logs/stream?token=...
// @access  Private/Admin
export const streamAdminLogs = async (req, res) => {
  try {
    const token = req.query.token;
    if (!token) {
      return res.status(401).json({ message: 'Not authorized, no token' });
    }
    const decoded = jwt.verify(String(token), process.env.JWT_SECRET);
    const user = await User.findById(decoded.id).select('-password');
    if (!user || user.isBlocked || user.role !== 'admin') {
      return res.status(401).json({ message: 'Not authorized as an admin' });
    }
  } catch (_) {
    return res.status(401).json({ message: 'Not authorized, token failed' });
  }

  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('X-Accel-Buffering', 'no');
  res.flushHeaders?.();

  const sendEvent = (event, data) => {
    res.write(`event: ${event}\n`);
    res.write(`data: ${JSON.stringify(data)}\n\n`);
  };

  sendEvent('connected', { ok: true });

  const onCreated = (doc) => sendEvent('admin_log_created', doc);
  systemEvents.on('admin_log_created', onCreated);

  const heartbeat = setInterval(() => {
    res.write(': keep-alive\n\n');
  }, 25000);

  req.on('close', () => {
    clearInterval(heartbeat);
    systemEvents.off('admin_log_created', onCreated);
  });
};

// @desc    Get admin activity logs
// @route   GET /api/admin-logs
// @access  Private/Admin
export const getAdminLogs = async (req, res) => {
  try {
    const { action, resource, search, page = 1, limit = 50 } = req.query;
    const filter = {};

    if (action && ['create', 'update', 'delete'].includes(action)) {
      filter.action = action;
    }
    if (
      resource &&
      ['product', 'category', 'order', 'shipping', 'user', 'message', 'content'].includes(resource)
    ) {
      filter.resource = resource;
    }
    if (search && search.trim()) {
      const regex = new RegExp(search.trim(), 'i');
      filter.$or = [
        { adminName: regex },
        { adminEmail: regex },
        { targetLabel: regex },
        { targetId: regex },
        { summary: regex },
      ];
    }

    const pageNum = Math.max(1, Number(page) || 1);
    const pageSize = Math.min(100, Math.max(1, Number(limit) || 50));

    const [logs, total, createCount, updateCount, deleteCount, allCount] =
      await Promise.all([
        AdminLog.find(filter)
          .populate('admin', 'fullName email image')
          .sort({ createdAt: -1 })
          .skip((pageNum - 1) * pageSize)
          .limit(pageSize),
        AdminLog.countDocuments(filter),
        AdminLog.countDocuments({ action: 'create' }),
        AdminLog.countDocuments({ action: 'update' }),
        AdminLog.countDocuments({ action: 'delete' }),
        AdminLog.countDocuments(),
      ]);

    res.json({
      logs,
      total,
      page: pageNum,
      pages: Math.ceil(total / pageSize) || 1,
      counts: {
        all: allCount,
        create: createCount,
        update: updateCount,
        delete: deleteCount,
      },
    });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Clear all admin activity logs
// @route   DELETE /api/admin-logs
// @access  Private/Admin
export const clearAdminLogs = async (req, res) => {
  try {
    await AdminLog.deleteMany({});
    res.json({ message: 'Activity logs cleared' });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};
