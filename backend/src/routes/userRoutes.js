import express from 'express';
import {
  registerUser,
  loginUser,
  getUserProfile,
  updateUserProfile,
  getUsers,
  blockUser,
  verify2FALogin,
  setup2FA,
  verify2FASetup,
  disable2FA,
  addToWishlist,
  removeFromWishlist,
  clearWishlist,
  getWishlist,
  googleAuth,
  adminUpdateUser,
  deleteUser
} from '../controllers/userController.js';
import {
  getMySessions,
  logoutCurrentSession,
  terminateSession,
  terminateOtherSessions,
} from '../controllers/sessionController.js';
import { protect, admin } from '../middlewares/authMiddleware.js';

const router = express.Router();

router.post('/register', registerUser);
router.post('/login', loginUser);
router.post('/logout', protect, logoutCurrentSession);
router.post('/google', googleAuth);
router.post('/verify-2fa', verify2FALogin);
router.post('/2fa/setup', protect, setup2FA);
router.post('/2fa/verify-setup', protect, verify2FASetup);
router.post('/2fa/disable', protect, disable2FA);

router.route('/profile').get(protect, getUserProfile).put(protect, updateUserProfile);
router.route('/sessions').get(protect, getMySessions).delete(protect, terminateOtherSessions);
router.route('/sessions/:sessionId').delete(protect, terminateSession);
router
  .route('/wishlist')
  .get(protect, getWishlist)
  .post(protect, addToWishlist)
  .delete(protect, clearWishlist);
router.route('/wishlist/:productId').delete(protect, removeFromWishlist);

router.route('/').get(protect, admin, getUsers);
router.route('/:id')
  .put(protect, admin, adminUpdateUser)
  .delete(protect, admin, deleteUser);
router.route('/:id/block').put(protect, admin, blockUser);

export default router;
