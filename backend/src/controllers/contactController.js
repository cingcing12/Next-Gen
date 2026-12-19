import ContactMessage from '../models/ContactMessage.js';

// @desc    Submit a contact / support message
// @route   POST /api/contact
// @access  Public
export const createMessage = async (req, res) => {
  try {
    const { topic, name, phone, email, message, source } = req.body;

    if (!name?.trim() || !email?.trim() || !message?.trim()) {
      return res.status(400).json({
        message: 'Name, email, and message are required.',
      });
    }

    const doc = await ContactMessage.create({
      topic: topic?.trim() || 'General Inquiry',
      name: name.trim(),
      phone: phone?.trim() || '',
      email: email.trim(),
      message: message.trim(),
      source: source === 'web' ? 'web' : 'mobile',
    });

    res.status(201).json({
      message: 'Message received! Our team will respond shortly.',
      data: doc,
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
        ContactMessage.find(filter).sort({ createdAt: -1 }),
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

    const updated = await doc.save();
    res.json(updated);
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
    res.json({ message: 'Message deleted' });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};
