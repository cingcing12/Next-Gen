import jwt from 'jsonwebtoken';
import Notification from '../models/Notification.js';
import User from '../models/User.js';
import { systemEvents } from '../events/systemEvents.js';

/**
 * Create a notification for a single user and emit an SSE event.
 */
export const notifyUser = async ({ userId, title, message, type = 'info', link = '' }) => {
  try {
    if (!userId) return null;
    const doc = await Notification.create({
      user: userId,
      title,
      message,
      type,
      link,
    });
    systemEvents.emit('notification_created', doc);
    return doc;
  } catch (err) {
    console.error('notifyUser error:', err.message);
    return null;
  }
};

/**
 * Create notifications for all active admin users and emit SSE events.
 */
export const notifyAdmins = async ({ title, message, type = 'info', link = '/admin' }) => {
  try {
    const admins = await User.find({
      role: 'admin',
      isBlocked: { $ne: true },
    }).select('_id');

    if (!admins.length) return [];

    const docs = await Notification.insertMany(
      admins.map((a) => ({
        user: a._id,
        title,
        message,
        type,
        link,
      }))
    );

    for (const doc of docs) {
      systemEvents.emit('notification_created', doc);
    }
    return docs;
  } catch (err) {
    console.error('notifyAdmins error:', err.message);
    return [];
  }
};

// @desc    SSE stream for user/admin notifications
// @route   GET /api/notifications/stream?token=...
// @access  Private (via token query param)
export const streamNotifications = async (req, res) => {
  let userId;
  try {
    const token = req.query.token;
    if (!token) {
      return res.status(401).json({ message: 'Not authorized, no token' });
    }
    const decoded = jwt.verify(String(token), process.env.JWT_SECRET);
    const user = await User.findById(decoded.id).select('_id isBlocked');
    if (!user || user.isBlocked) {
      return res.status(401).json({ message: 'Not authorized' });
    }
    userId = user._id.toString();
  } catch (_) {
    return res.status(401).json({ message: 'Not authorized, token failed' });
  }

  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('X-Accel-Buffering', 'no');
  res.flushHeaders?.();

  const onNotification = (doc) => {
    if (doc?.user?.toString() === userId) {
      res.write('event: notification_created\n');
      res.write(`data: ${JSON.stringify(doc)}\n\n`);
    }
  };

  const onUserBlocked = (data) => {
    if (data?._id?.toString() === userId && data?.isBlocked) {
      res.write('event: user_blocked\n');
      res.write(`data: ${JSON.stringify(data)}\n\n`);
    }
  };

  const onUserDeleted = (data) => {
    if (data?._id?.toString() === userId) {
      res.write('event: user_deleted\n');
      res.write(`data: ${JSON.stringify(data)}\n\n`);
    }
  };

  const onOrderUpdated = (data) => {
    const orderUserId = typeof data?.user === 'object' ? data?.user?._id?.toString() : data?.user?.toString();
    if (orderUserId === userId) {
      res.write('event: order_updated\n');
      res.write(`data: ${JSON.stringify(data)}\n\n`);
    }
  };

  systemEvents.on('notification_created', onNotification);
  systemEvents.on('user_blocked', onUserBlocked);
  systemEvents.on('user_deleted', onUserDeleted);
  systemEvents.on('order_updated', onOrderUpdated);

  const heartbeat = setInterval(() => {
    res.write(': keep-alive\n\n');
  }, 25000);

  req.on('close', () => {
    clearInterval(heartbeat);
    systemEvents.off('notification_created', onNotification);
    systemEvents.off('user_blocked', onUserBlocked);
    systemEvents.off('user_deleted', onUserDeleted);
    systemEvents.off('order_updated', onOrderUpdated);
  });
};

// @desc    Get user notifications
// @route   GET /api/notifications
// @access  Private
export const getNotifications = async (req, res) => {
  try {
    const notifications = await Notification.find({ user: req.user._id }).sort({
      createdAt: -1,
    });
    res.json(notifications);
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

// @desc    Mark a notification as read
// @route   PUT /api/notifications/:id/read
// @access  Private
export const markAsRead = async (req, res) => {
  try {
    const notification = await Notification.findById(req.params.id);

    if (notification) {
      if (notification.user.toString() !== req.user._id.toString()) {
        return res.status(401).json({ message: 'Not authorized' });
      }

      notification.isRead = true;
      const updatedNotification = await notification.save();
      res.json(updatedNotification);
    } else {
      res.status(404).json({ message: 'Notification not found' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

// @desc    Mark all notifications as read
// @route   PUT /api/notifications/read-all
// @access  Private
export const markAllAsRead = async (req, res) => {
  try {
    await Notification.updateMany(
      { user: req.user._id, isRead: false },
      { $set: { isRead: true } }
    );
    res.json({ message: 'All notifications marked as read' });
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};
