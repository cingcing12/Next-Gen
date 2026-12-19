import express from 'express';
import { protect } from '../middlewares/authMiddleware.js';
import {
  getNotifications,
  markAsRead,
  markAllAsRead,
  streamNotifications,
} from '../controllers/notificationController.js';

const router = express.Router();

router.get('/stream', streamNotifications);
router.route('/').get(protect, getNotifications);
router.route('/read-all').put(protect, markAllAsRead);
router.route('/:id/read').put(protect, markAsRead);

export default router;
