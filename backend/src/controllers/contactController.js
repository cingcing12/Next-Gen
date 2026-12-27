import jwt from 'jsonwebtoken';
import ContactMessage from '../models/ContactMessage.js';
import User from '../models/User.js';
import { systemEvents } from '../events/systemEvents.js';
import { notifyAdmins, notifyUser } from './notificationController.js';
import { recordAdminLog } from './adminLogController.js';

const USER_FIELDS = 'fullName email image';

// @desc    SSE stream for real-time contact messages (Admin)
// @route   GET /api/contact/stream?token=...
// @access  Private/Admin
export const streamMessages = async (req, res) => {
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

  const onCreated = (doc) => sendEvent('contact_created', doc);
  const onUpdated = (doc) => sendEvent('contact_updated', doc);
  const onDeleted = (payload) => sendEvent('contact_deleted', payload);

  systemEvents.on('contact_created', onCreated);
  systemEvents.on('contact_updated', onUpdated);
  systemEvents.on('contact_deleted', onDeleted);

  const heartbeat = setInterval(() => {
    res.write(': keep-alive\n\n');
  }, 25000);

  req.on('close', () => {
    clearInterval(heartbeat);
    systemEvents.off('contact_created', onCreated);
    systemEvents.off('contact_updated', onUpdated);
    systemEvents.off('contact_deleted', onDeleted);
  });
};

// @desc    SSE stream for logged-in customer's own live chat threads
// @route   GET /api/contact/my/stream?token=...
// @access  Private (Customer)
export const streamMyMessages = async (req, res) => {
  let userId = '';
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

  const sendEvent = (event, data) => {
    res.write(`event: ${event}\n`);
    res.write(`data: ${JSON.stringify(data)}\n\n`);
  };

  sendEvent('connected', { ok: true });

  const belongsToUser = (doc) => {
    const docUserId = doc?.user?._id ? doc.user._id.toString() : doc?.user?.toString?.();
    return docUserId === userId;
  };

  const onCreated = (doc) => {
    if (belongsToUser(doc)) sendEvent('contact_created', doc);
  };
  const onUpdated = (doc) => {
    if (belongsToUser(doc)) sendEvent('contact_updated', doc);
  };
  const onDeleted = (payload) => sendEvent('contact_deleted', payload);

  systemEvents.on('contact_created', onCreated);
  systemEvents.on('contact_updated', onUpdated);
  systemEvents.on('contact_deleted', onDeleted);

  const heartbeat = setInterval(() => {
    res.write(': keep-alive\n\n');
  }, 25000);

  req.on('close', () => {
    clearInterval(heartbeat);
    systemEvents.off('contact_created', onCreated);
    systemEvents.off('contact_updated', onUpdated);
    systemEvents.off('contact_deleted', onDeleted);
  });
};

// @desc    Get logged-in customer's own contact / live chat threads
// @route   GET /api/contact/my
// @access  Private
export const getMyMessages = async (req, res) => {
  try {
    const messages = await ContactMessage.find({ user: req.user._id })
      .populate('user', USER_FIELDS)
      .sort({ updatedAt: -1 })
      .limit(30);
    res.json({ messages });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Customer sends a live chat reply on their own thread
// @route   POST /api/contact/:id/customer-reply
// @access  Private
export const customerReplyToMessage = async (req, res) => {
  try {
    const { text } = req.body;
    if (!text?.trim()) {
      return res.status(400).json({ message: 'Message cannot be empty.' });
    }

    const doc = await ContactMessage.findById(req.params.id);
    if (!doc) {
      return res.status(404).json({ message: 'Conversation not found.' });
    }

    if (!doc.user || doc.user.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Not authorized to reply to this conversation.' });
    }

    doc.replies.push({
      senderRole: 'customer',
      senderName: req.user.fullName || doc.name || 'Customer',
      text: text.trim(),
    });
    doc.status = 'new';
    await doc.save();

    const populated = await ContactMessage.findById(doc._id).populate(
      'user',
      USER_FIELDS
    );

    systemEvents.emit('contact_updated', populated);

    const snippet =
      text.trim().length > 60 ? `${text.trim().slice(0, 60)}...` : text.trim();
    await notifyAdmins({
      title: `Live Chat: ${doc.topic}`,
      message: `${req.user.fullName || doc.name}: ${snippet}`,
      type: 'contact',
      link: '/admin/messages',
    });

    res.json(populated);
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Submit a contact / support message
// @route   POST /api/contact
// @access  Public (optionalAuth attaches user if logged in)
export const createMessage = async (req, res) => {
  try {
    const { topic, name, phone, email, message, source } = req.body;

    if (!name?.trim() || !email?.trim() || !message?.trim()) {
      return res.status(400).json({
        message: 'Name, email, and message are required.',
      });
    }

    const doc = await ContactMessage.create({
      user: req.user?._id || null,
      topic: topic?.trim() || 'General Inquiry',
      name: name.trim(),
      phone: phone?.trim() || '',
      email: email.trim(),
      message: message.trim(),
      source: source === 'web' ? 'web' : 'mobile',
    });

    const populated = await ContactMessage.findById(doc._id).populate(
      'user',
      USER_FIELDS
    );

    systemEvents.emit('contact_created', populated);

    const senderLabel = populated.user?.fullName
      ? `${populated.user.fullName} (Account)`
      : `${populated.name} (Guest)`;
    const snippet =
      populated.message.length > 60
        ? `${populated.message.slice(0, 60)}...`
        : populated.message;

    await notifyAdmins({
      title: `New Contact: ${populated.topic}`,
      message: `${senderLabel}: ${snippet}`,
      type: 'contact',
      link: '/admin/messages',
    });

    res.status(201).json({
      message: 'Message received! Our team will respond shortly.',
      data: populated,
    });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Get all contact messages (Admin)
// @route   GET /api/contact
// @access  Private/Admin
export const getMessages = async (req, res) => {
  try {
    const { status, search } = req.query;
    const filter = {};

    if (status && ['new', 'read', 'replied'].includes(status)) {
      filter.status = status;
    }

    if (search && search.trim()) {
      const regex = new RegExp(search.trim(), 'i');
      filter.$or = [
        { name: regex },
        { email: regex },
        { phone: regex },
        { topic: regex },
        { message: regex },
      ];
    }

    const [messages, totalCount, newCount, readCount, repliedCount] =
      await Promise.all([
        ContactMessage.find(filter)
          .populate('user', USER_FIELDS)
          .sort({ createdAt: -1 }),
        ContactMessage.countDocuments(),
        ContactMessage.countDocuments({ status: 'new' }),
        ContactMessage.countDocuments({ status: 'read' }),
        ContactMessage.countDocuments({ status: 'replied' }),
      ]);

    res.json({
      messages,
      counts: {
        total: totalCount,
        new: newCount,
        read: readCount,
        replied: repliedCount,
      },
    });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Update message status or admin note (Admin)
// @route   PATCH /api/contact/:id
// @access  Private/Admin
export const updateMessageStatus = async (req, res) => {
  try {
    const { status, adminNote } = req.body;
    const doc = await ContactMessage.findById(req.params.id);

    if (!doc) {
      return res.status(404).json({ message: 'Message not found' });
    }

    if (status && ['new', 'read', 'replied'].includes(status)) {
      doc.status = status;
    }
    if (typeof adminNote === 'string') {
      doc.adminNote = adminNote.trim();
    }

    await doc.save();
    const populated = await ContactMessage.findById(doc._id).populate(
      'user',
      USER_FIELDS
    );
    systemEvents.emit('contact_updated', populated);
    await recordAdminLog({
      req,
      action: 'update',
      resource: 'message',
      targetId: populated._id,
      targetLabel: populated.name,
      summary: `Updated message from "${populated.name}" (${populated.status})`,
      details: { topic: populated.topic, status: populated.status },
    });
    res.json(populated);
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Reply to a customer contact message (Admin)
// @route   POST /api/contact/:id/reply
// @access  Private/Admin
export const replyToMessage = async (req, res) => {
  try {
    const { text } = req.body;
    if (!text?.trim()) {
      return res.status(400).json({ message: 'Reply message cannot be empty.' });
    }

    const doc = await ContactMessage.findById(req.params.id);
    if (!doc) {
      return res.status(404).json({ message: 'Message not found' });
    }

    doc.replies.push({
      senderRole: 'admin',
      senderName: req.user?.fullName || 'Next-Gen Support',
      text: text.trim(),
    });
    doc.status = 'replied';
    await doc.save();

    const populated = await ContactMessage.findById(doc._id).populate(
      'user',
      USER_FIELDS
    );

    systemEvents.emit('contact_updated', populated);

    // Notify logged-in customer in real time
    if (doc.user) {
      await notifyUser({
        userId: doc.user,
        title: `Support Reply: ${doc.topic}`,
        message: text.trim(),
        type: 'contact',
        link: '/contact',
      });
    }

    await recordAdminLog({
      req,
      action: 'update',
      resource: 'message',
      targetId: populated._id,
      targetLabel: populated.name,
      summary: `Replied to "${populated.name}" on "${populated.topic}"`,
      details: { reply: text.trim() },
    });

    res.json(populated);
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Delete a contact message (Admin)
// @route   DELETE /api/contact/:id
// @access  Private/Admin
export const deleteMessage = async (req, res) => {
  try {
    const doc = await ContactMessage.findByIdAndDelete(req.params.id);
    if (!doc) {
      return res.status(404).json({ message: 'Message not found' });
    }
    systemEvents.emit('contact_deleted', { _id: doc._id, status: doc.status });
    await recordAdminLog({
      req,
      action: 'delete',
      resource: 'message',
      targetId: doc._id,
      targetLabel: doc.name,
      summary: `Deleted message from "${doc.name}" (${doc.topic})`,
    });
    res.json({ message: 'Message deleted' });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};
