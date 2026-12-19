import express from 'express';
import {
  createMessage,
  getMessages,
  updateMessageStatus,
  deleteMessage,
} from '../controllers/contactController.js';
import { protect, admin } from '../middlewares/authMiddleware.js';

const router = express.Router();

router.post('/', createMessage);
router.get('/', protect, admin, getMessages);
router.patch('/:id', protect, admin, updateMessageStatus);
router.delete('/:id', protect, admin, deleteMessage);

export default router;
