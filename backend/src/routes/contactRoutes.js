import express from 'express';
import {
  createMessage,
  getMessages,
  getMyMessages,
  updateMessageStatus,
  replyToMessage,
  customerReplyToMessage,
  deleteMessage,
  streamMessages,
  streamMyMessages,
} from '../controllers/contactController.js';
import { protect, optionalAuth, admin } from '../middlewares/authMiddleware.js';

const router = express.Router();

router.get('/stream', streamMessages);
router.get('/my/stream', streamMyMessages);
router.get('/my', protect, getMyMessages);
router.post('/', optionalAuth, createMessage);
router.post('/:id/customer-reply', protect, customerReplyToMessage);
router.get('/', protect, admin, getMessages);
router.patch('/:id', protect, admin, updateMessageStatus);
router.post('/:id/reply', protect, admin, replyToMessage);
router.delete('/:id', protect, admin, deleteMessage);

export default router;
