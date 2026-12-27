import mongoose from 'mongoose';
import User from '../models/User.js';
import Product from '../models/Product.js';
import jwt from 'jsonwebtoken';
import speakeasy from 'speakeasy';
import qrcode from 'qrcode';
import { OAuth2Client } from 'google-auth-library';
import { systemEvents } from '../events/systemEvents.js';
import { recordAdminLog } from './adminLogController.js';

import { createUserSession } from './sessionController.js';

const generateToken = (id, sid = null) => {
  const payload = sid ? { id, sid } : { id };
  return jwt.sign(payload, process.env.JWT_SECRET, {
    expiresIn: '30d',
  });
};

export const registerUser = async (req, res) => {
  const { fullName, email, password, phone, address, telegramUsername } = req.body;

  try {
    const userExists = await User.findOne({ email });

    if (userExists) {
      return res.status(400).json({ message: 'User already exists' });
    }

    const user = await User.create({
      fullName,
      email,
      password,
      phone,
      address,
      telegramUsername,
    });

    if (user) {
      const { token } = await createUserSession(user._id, req, 'email');
      res.status(201).json({
        _id: user._id,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        token,
      });
    } else {
      res.status(400).json({ message: 'Invalid user data' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const loginUser = async (req, res) => {
  const { email, password } = req.body;

  try {
    const user = await User.findOne({ email });

    if (user && (await user.matchPassword(password))) {
      if (user.isBlocked) {
        return res.status(403).json({ message: 'User is blocked' });
      }

      if (user.twoFactorEnabled && user.twoFactorSecret) {
        return res.json({
          twoFactorRequired: true,
          userId: user._id,
        });
      }

      const { token } = await createUserSession(user._id, req, 'email');
      res.json({
        _id: user._id,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        image: user.image,
        token,
      });
    } else {
      res.status(401).json({ message: 'Invalid email or password' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const verify2FALogin = async (req, res) => {
  const { userId, token } = req.body;
  try {
    const user = await User.findById(userId);
    if (!user) return res.status(404).json({ message: 'User not found' });

    const cleanToken = String(token || '').replace(/\s+/g, '');
    if (!/^\d{6}$/.test(cleanToken)) {
      return res.status(400).json({ message: 'Please enter a valid 6-digit code' });
    }

    const verified = speakeasy.totp.verify({
      secret: user.twoFactorSecret,
      encoding: 'base32',
      token: cleanToken,
      window: 1,
    });

    if (verified) {
      const { token: sessionToken } = await createUserSession(user._id, req, '2fa');
      res.json({
        _id: user._id,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        image: user.image,
        token: sessionToken,
      });
    } else {
      res.status(401).json({ message: 'Invalid 6-digit verification code' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const setup2FA = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    if (!user) return res.status(404).json({ message: 'User not found' });

    const secret = speakeasy.generateSecret({
      name: `Next-Gen (${user.email})`,
      issuer: 'Next-Gen Streetwear',
    });

    user.twoFactorSecret = secret.base32;
    await user.save();

    const qrCode = await qrcode.toDataURL(secret.otpauth_url);

    res.json({
      qrCode,
      secret: secret.base32,
    });
  } catch (error) {
    res.status(500).json({ message: 'Failed to generate 2FA setup', error: error.message });
  }
};

export const verify2FASetup = async (req, res) => {
  try {
    const cleanToken = String(req.body?.token || '').replace(/\s+/g, '');
    if (!/^\d{6}$/.test(cleanToken)) {
      return res.status(400).json({ message: 'Please enter a valid 6-digit code' });
    }

    const user = await User.findById(req.user._id);
    if (!user) return res.status(404).json({ message: 'User not found' });
    if (!user.twoFactorSecret) {
      return res.status(400).json({ message: 'Please generate a 2FA QR code first' });
    }

    const verified = speakeasy.totp.verify({
      secret: user.twoFactorSecret,
      encoding: 'base32',
      token: cleanToken,
      window: 1,
    });

    if (!verified) {
      return res.status(400).json({ message: 'Invalid 6-digit code. Try again.' });
    }

    user.twoFactorEnabled = true;
    await user.save();

    res.json({ twoFactorEnabled: true, message: 'Two-factor authentication enabled' });
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

export const disable2FA = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    if (!user) return res.status(404).json({ message: 'User not found' });

    if (user.twoFactorSecret) {
      const cleanToken = String(req.body?.token || '').replace(/\s+/g, '');
      if (!/^\d{6}$/.test(cleanToken)) {
        return res.status(400).json({ message: 'Enter your 6-digit authenticator code to disable 2FA' });
      }
      const verified = speakeasy.totp.verify({
        secret: user.twoFactorSecret,
        encoding: 'base32',
        token: cleanToken,
        window: 1,
      });
      if (!verified) {
        return res.status(400).json({ message: 'Invalid 6-digit code' });
      }
    }

    user.twoFactorEnabled = false;
    user.twoFactorSecret = undefined;
    await user.save();

    res.json({ twoFactorEnabled: false, message: 'Two-factor authentication disabled' });
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

export const getUserProfile = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    if (user) {
      res.json(user);
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const updateUserProfile = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    if (user) {
      user.fullName = req.body.name || user.fullName;
      user.email = req.body.email || user.email;
      user.phone = req.body.phone || user.phone;
      user.address = req.body.address || user.address;
      user.location = req.body.location || user.location;
      user.telegramUsername = req.body.telegram || user.telegramUsername;
      if (req.body.password) {
        user.password = req.body.password;
      }
      if (req.body.is2FAEnabled !== undefined) {
        user.twoFactorEnabled = req.body.is2FAEnabled;
      } else if (req.body.twoFactorEnabled !== undefined) {
        user.twoFactorEnabled = req.body.twoFactorEnabled;
      }
      if (req.body.image) {
        user.image = req.body.image;
      }

      const updatedUser = await user.save();
      systemEvents.emit('user_updated', updatedUser);
      res.json({
        _id: updatedUser._id,
        fullName: updatedUser.fullName,
        email: updatedUser.email,
        phone: updatedUser.phone,
        address: updatedUser.address,
        location: updatedUser.location,
        telegramUsername: updatedUser.telegramUsername,
        image: updatedUser.image,
        role: updatedUser.role,
        twoFactorEnabled: updatedUser.twoFactorEnabled,
        token: generateToken(updatedUser._id, req.sessionId),
      });
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    console.error('Update Profile Error:', error);
    res.status(500).json({ message: error.message || 'Server Error' });
  }
};

export const getUsers = async (req, res) => {
  try {
    const users = await User.find({});
    res.json(users);
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const blockUser = async (req, res) => {
  try {
    const user = await User.findById(req.params.id);
    if (user) {
      user.isBlocked = !user.isBlocked;
      await user.save();
      
      systemEvents.emit('user_blocked', { _id: user._id, isBlocked: user.isBlocked });

      await recordAdminLog({
        req,
        action: 'update',
        resource: 'user',
        targetId: user._id,
        targetLabel: user.fullName || user.email,
        summary: `${user.isBlocked ? 'Blocked' : 'Unblocked'} user "${user.fullName || user.email}"`,
        details: { isBlocked: user.isBlocked, email: user.email },
      });

      res.json(user);
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const addToWishlist = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    const productId = req.body.productId;

    if (!user.wishlist.some(id => id.toString() === productId)) {
      user.wishlist.push(productId);
      await user.save();
      const updatedProduct = await Product.findByIdAndUpdate(productId, { $inc: { wishlistCount: 1 } }, { returnDocument: 'after' });
      if (updatedProduct) {
        systemEvents.emit('product_updated', updatedProduct);
      }
    }
    
    const populatedUser = await User.findById(user._id).populate('wishlist');
    res.json(populatedUser.wishlist);
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

export const getWishlist = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).populate('wishlist');
    res.json(user.wishlist);
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

export const removeFromWishlist = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    const productId = req.params.productId;

    if (user.wishlist.some(id => id.toString() === productId)) {
      user.wishlist = user.wishlist.filter((id) => id.toString() !== productId);
      await user.save();
      const updatedProduct = await Product.findByIdAndUpdate(productId, { $inc: { wishlistCount: -1 } }, { returnDocument: 'after' });
      if (updatedProduct) {
        systemEvents.emit('product_updated', updatedProduct);
      }
    }
    
    const populatedUser = await User.findById(user._id).populate('wishlist');
    res.json(populatedUser.wishlist);
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

export const clearWishlist = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('wishlist');
    const ids = [
      ...new Set(
        (user?.wishlist || [])
          .map((id) => id?.toString())
          .filter((id) => id && mongoose.Types.ObjectId.isValid(id))
      ),
    ];

    await User.findByIdAndUpdate(req.user._id, { $set: { wishlist: [] } });

    if (ids.length > 0) {
      await Promise.all(
        ids.map(async (productId) => {
          try {
            const updatedProduct = await Product.findByIdAndUpdate(
              productId,
              { $inc: { wishlistCount: -1 } },
              { returnDocument: 'after' }
            );
            if (updatedProduct) {
              systemEvents.emit('product_updated', updatedProduct);
            }
          } catch (_) {
            // Ignore missing/deleted product
          }
        })
      );
    }

    res.json([]);
  } catch (error) {
    console.error('clearWishlist error:', error);
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};

// @desc    Google OAuth Sign-In / Sign-Up
// @route   POST /api/users/google
// @access  Public
export const googleAuth = async (req, res) => {
  const { credential, accessToken } = req.body;
  if (!credential && !accessToken) {
    return res.status(400).json({ message: 'Google credential is required' });
  }

  try {
    let googleId, email, name, picture;

    if (credential) {
      const client = new OAuth2Client(process.env.GOOGLE_CLIENT_ID);
      const ticket = await client.verifyIdToken({
        idToken: credential,
        audience: process.env.GOOGLE_CLIENT_ID,
      });
      const payload = ticket.getPayload();
      ({ sub: googleId, email, name, picture } = payload);
    } else {
      const userInfoRes = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
        headers: { Authorization: `Bearer ${accessToken}` },
      });
      if (!userInfoRes.ok) {
        return res.status(401).json({ message: 'Invalid Google access token' });
      }
      const userInfo = await userInfoRes.json();
      ({ sub: googleId, email, name, picture } = userInfo);
    }

    // Check if user already exists (by googleId or email)
    let user = await User.findOne({ $or: [{ googleId }, { email }] });

    if (user) {
      // If existing email user, link their googleId
      if (!user.googleId) {
        user.googleId = googleId;
        if (picture && !user.image.includes('via.placeholder')) user.image = picture;
        await user.save();
      }
    } else {
      // Create new user from Google profile
      user = await User.create({
        fullName: name,
        email,
        googleId,
        image: picture || 'https://via.placeholder.com/150',
        password: null,
      });
    }

    if (user.isBlocked) {
      return res.status(403).json({ message: 'Your account has been blocked.' });
    }

    if (user.twoFactorEnabled && user.twoFactorSecret) {
      return res.json({
        twoFactorRequired: true,
        userId: user._id,
      });
    }

    const { token: sessionToken } = await createUserSession(user._id, req, 'google');
    res.json({
      _id: user._id,
      fullName: user.fullName,
      email: user.email,
      role: user.role,
      image: user.image,
      token: sessionToken,
    });
  } catch (error) {
    console.error('Google Auth Error:', error.message);
    res.status(401).json({ message: 'Google authentication failed', error: error.message });
  }
};

export const adminUpdateUser = async (req, res) => {
  try {
    const user = await User.findById(req.params.id);
    if (user) {
      user.fullName = req.body.name || user.fullName;
      user.email = req.body.email || user.email;
      user.phone = req.body.phone !== undefined ? req.body.phone : user.phone;
      user.telegramUsername = req.body.telegram !== undefined ? req.body.telegram : user.telegramUsername;
      
      if (req.body.role) {
        user.role = req.body.role;
        user.isAdmin = req.body.role === 'admin';
      }

      if (req.body.password) {
        user.password = req.body.password;
      }

      const updatedUser = await user.save();
      systemEvents.emit('user_updated', updatedUser);

      await recordAdminLog({
        req,
        action: 'update',
        resource: 'user',
        targetId: updatedUser._id,
        targetLabel: updatedUser.fullName || updatedUser.email,
        summary: `Updated user "${updatedUser.fullName || updatedUser.email}" (${updatedUser.role})`,
        details: { email: updatedUser.email, role: updatedUser.role },
      });

      res.json(updatedUser);
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error' });
  }
};

export const deleteUser = async (req, res) => {
  try {
    const user = await User.findById(req.params.id);
    if (user) {
      // Prevent deleting self or other safeguards could be here
      await user.deleteOne();
      systemEvents.emit('user_deleted', { _id: user._id });
      await recordAdminLog({
        req,
        action: 'delete',
        resource: 'user',
        targetId: user._id,
        targetLabel: user.fullName || user.email,
        summary: `Deleted user "${user.fullName || user.email}"`,
        details: { email: user.email },
      });
      res.json({ message: 'User removed' });
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    res.status(500).json({ message: 'Server Error', error: error.message });
  }
};
