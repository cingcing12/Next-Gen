import mongoose from 'mongoose';

const replySchema = new mongoose.Schema(
  {
    senderRole: {
      type: String,
      enum: ['admin', 'customer'],
      default: 'admin',
    },
    senderName: {
      type: String,
      trim: true,
      default: 'Admin',
    },
    text: {
      type: String,
      required: true,
      trim: true,
    },
    createdAt: {
      type: Date,
      default: Date.now,
    },
  },
  { _id: true }
);

const contactMessageSchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    topic: {
      type: String,
      required: true,
      trim: true,
      default: 'General Inquiry',
    },
    name: {
      type: String,
      required: true,
      trim: true,
    },
    phone: {
      type: String,
      trim: true,
      default: '',
    },
    email: {
      type: String,
      required: true,
      trim: true,
    },
    message: {
      type: String,
      required: true,
      trim: true,
    },
    source: {
      type: String,
      enum: ['mobile', 'web'],
      default: 'mobile',
    },
    status: {
      type: String,
      enum: ['new', 'read', 'replied'],
      default: 'new',
    },
    adminNote: {
      type: String,
      trim: true,
      default: '',
    },
    replies: {
      type: [replySchema],
      default: [],
    },
  },
  { timestamps: true }
);

const ContactMessage = mongoose.model('ContactMessage', contactMessageSchema);

export default ContactMessage;
