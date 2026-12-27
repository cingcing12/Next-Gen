import jwt from 'jsonwebtoken';
import UserSession from '../models/UserSession.js';
import { systemEvents } from '../events/systemEvents.js';
import { notifyUser } from './notificationController.js';

export const parseClientInfo = (req) => {
  const ua = (req.headers['user-agent'] || '').toString();
  const forwarded = req.headers['x-forwarded-for'];
  const rawIp =
    (typeof forwarded === 'string' && forwarded.split(',')[0].trim()) ||
    req.ip ||
    req.socket?.remoteAddress ||
    'Unknown IP';
  const ipAddress = rawIp === '::1' ? '127.0.0.1' : rawIp.replace(/^::ffff:/, '');

  let deviceType = 'desktop';
  if (/tablet|ipad/i.test(ua)) deviceType = 'tablet';
  else if (/mobile|android|iphone|dart|flutter/i.test(ua)) deviceType = 'mobile';

  let os = 'Unknown OS';
  if (/windows/i.test(ua)) os = 'Windows';
  else if (/mac os x|macintosh/i.test(ua)) os = 'macOS';
  else if (/android/i.test(ua)) os = 'Android';
  else if (/iphone|ipad|ios/i.test(ua)) os = 'iOS';
  else if (/linux/i.test(ua)) os = 'Linux';

  let browser = 'Browser';
  if (/dart|flutter/i.test(ua)) browser = 'Next-Gen Mobile App';
  else if (/edg/i.test(ua)) browser = 'Edge';
  else if (/opr|opera/i.test(ua)) browser = 'Opera';
  else if (/chrome|crios/i.test(ua)) browser = 'Chrome';
  else if (/firefox|fxios/i.test(ua)) browser = 'Firefox';
  else if (/safari/i.test(ua)) browser = 'Safari';

  const deviceName =
    browser === 'Next-Gen Mobile App' ? `Mobile App (${os})` : `${browser} on ${os}`;

  return { deviceType, os, browser, deviceName, ipAddress, userAgent: ua };
};

export const createUserSession = async (userId, req, loginMethod = 'email') => {
  const info = parseClientInfo(req);
  const existingCount = await UserSession.countDocuments({ user: userId });
  const session = await UserSession.create({
    user: userId,
    ...info,
    loginMethod,
    lastActiveAt: new Date(),
  });
  const token = jwt.sign(
    { id: userId, sid: session._id.toString() },
    process.env.JWT_SECRET,
    { expiresIn: '30d' }
  );

  systemEvents.emit('session_created', {
    userId: userId.toString(),
    session: session.toObject(),
  });

  if (existingCount > 0) {
    try {
      await notifyUser({
        userId,
        title: 'New Sign-In Detected',
        message: `${info.deviceName} (${info.ipAddress}) signed in via ${loginMethod.toUpperCase()}.`,
        type: 'security',
        link: '/profile?tab=security',
      });
    } catch (_) {}
  }

  return { session, token };
};

// @desc    Get all active sessions for logged-in user
// @route   GET /api/users/sessions
// @access  Private
export const getMySessions = async (req, res) => {
  try {
    let currentId = req.sessionId ? req.sessionId.toString() : null;
    let refreshedToken = null;

    // Upgrade legacy tokens (logged in before session tracking) seamlessly
    if (!currentId) {
      const info = parseClientInfo(req);
      const created = await UserSession.create({
        user: req.user._id,
        ...info,
        loginMethod: 'email',
        lastActiveAt: new Date(),
      });
      currentId = created._id.toString();
      refreshedToken = jwt.sign(
        { id: req.user._id, sid: currentId },
        process.env.JWT_SECRET,
        { expiresIn: '30d' }
      );
    }

    const sessions = await UserSession.find({ user: req.user._id }).sort({
      lastActiveAt: -1,
    });
    const formatted = sessions.map((s) => ({
      ...s.toObject(),
      isCurrent: currentId ? s._id.toString() === currentId : false,
    }));
    res.json({
      currentSessionId: currentId,
      refreshedToken,
      sessions: formatted,
    });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Logout current device and terminate its session
// @route   POST /api/users/logout
// @access  Private
export const logoutCurrentSession = async (req, res) => {
  try {
    if (req.sessionId) {
      await UserSession.findByIdAndDelete(req.sessionId);
      systemEvents.emit('session_terminated', {
        userId: req.user._id.toString(),
        sessionId: req.sessionId.toString(),
      });
    }
    res.json({ message: 'Logged out and session terminated' });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Terminate a specific session
// @route   DELETE /api/users/sessions/:sessionId
// @access  Private
export const terminateSession = async (req, res) => {
  try {
    const session = await UserSession.findById(req.params.sessionId);
    if (!session) {
      return res.status(404).json({ message: 'Session not found' });
    }
    if (session.user.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Not authorized to terminate this session' });
    }
    await UserSession.findByIdAndDelete(session._id);

    systemEvents.emit('session_terminated', {
      userId: req.user._id.toString(),
      sessionId: session._id.toString(),
    });

    res.json({ message: 'Session terminated successfully', sessionId: session._id });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};

// @desc    Terminate all other sessions except current
// @route   DELETE /api/users/sessions
// @access  Private
export const terminateOtherSessions = async (req, res) => {
  try {
    const filter = { user: req.user._id };
    if (req.sessionId) {
      filter._id = { $ne: req.sessionId };
    }
    const result = await UserSession.deleteMany(filter);

    systemEvents.emit('session_terminated', {
      userId: req.user._id.toString(),
      exceptSessionId: req.sessionId ? req.sessionId.toString() : null,
    });

    res.json({
      message: `Terminated ${result.deletedCount} other session(s)`,
      deletedCount: result.deletedCount,
    });
  } catch (error) {
    res.status(500).json({ message: error.message || 'Server error' });
  }
};
