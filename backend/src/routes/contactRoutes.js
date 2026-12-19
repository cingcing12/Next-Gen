import express from 'express';
import {
  createMessage,
  getMessages,
  updateMessageStatus,
  replyToMessage,
  deleteMessage,
  streamMessages,
} from '../controllers/contactController.js';
import { protect, optionalAuth, admin } from '../middlewares/authMiddleware.js';

const router = express.Router();

router.get('/stream', streamMessages);
router.post('/', optionalAuth, createMessage);
router.get('/', protect, admin, getMessages);
router.patch('/:id', protect, admin, updateMessageStatus);
router.post('/:id/reply', protect, admin, replyToMessage);
router.delete('/:id', protect, admin, deleteMessage);

export default router;
