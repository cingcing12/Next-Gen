import mongoose from 'mongoose';

const adminLogSchema = new mongoose.Schema(
  {
    admin: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    adminName: {
      type: String,
      trim: true,
      default: 'Admin',
    },
    adminEmail: {
      type: String,
      trim: true,
      default: '',
    },
    action: {
      type: String,
      enum: ['create', 'update', 'delete'],
      required: true,
    },
    resource: {
      type: String,
      enum: ['product', 'category', 'order', 'shipping', 'user', 'message', 'content'],
      required: true,
    },
    targetId: {
      type: String,
      default: '',
    },
    targetLabel: {
      type: String,
      trim: true,
      default: '',
    },
    summary: {
      type: String,
      required: true,
      trim: true,
    },
    details: {
      type: mongoose.Schema.Types.Mixed,
      default: null,
    },
    ip: {
      type: String,
      default: '',
    },
  },
  { timestamps: true }
);

adminLogSchema.index({ createdAt: -1 });
adminLogSchema.index({ action: 1, resource: 1 });

const AdminLog = mongoose.model('AdminLog', adminLogSchema);

export default AdminLog;
