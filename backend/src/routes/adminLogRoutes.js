import express from 'express';
import {
  getAdminLogs,
  streamAdminLogs,
  clearAdminLogs,
} from '../controllers/adminLogController.js';
import { protect, admin } from '../middlewares/authMiddleware.js';

const router = express.Router();

router.get('/stream', streamAdminLogs);
router
  .route('/')
  .get(protect, admin, getAdminLogs)
  .delete(protect, admin, clearAdminLogs);

export default router;
