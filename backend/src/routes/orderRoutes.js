import express from 'express';
import {
  addOrderItems,
  getOrderById,
  updateOrderToPaid,
  updateOrderToDispatched,
  updateOrderToDelivered,
  confirmOrderDeliveredByUser,
  getOrders,
  getMyOrders,
} from '../controllers/orderController.js';
import { protect, admin } from '../middlewares/authMiddleware.js';

const router = express.Router();

router.route('/').post(protect, addOrderItems).get(protect, admin, getOrders);
router.route('/myorders').get(protect, getMyOrders);
router.route('/:id').get(protect, getOrderById);
router.route('/:id/pay').put(protect, updateOrderToPaid);
router.route('/:id/dispatch').put(protect, admin, updateOrderToDispatched);
router.route('/:id/deliver').put(protect, admin, updateOrderToDelivered);
router.route('/:id/confirm-delivery').put(protect, confirmOrderDeliveredByUser);

export default router;
