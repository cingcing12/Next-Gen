import axios from 'axios';
import { useAuthStore } from '../stores/auth';

const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL || '/api', // Use Vite env variable or fallback
  headers: {
    'Content-Type': 'application/json'
  }
});

// Add a request interceptor to inject the token
api.interceptors.request.use(
  (config) => {
    const authStore = useAuthStore();
    if (authStore.token) {
      config.headers.Authorization = `Bearer ${authStore.token}`;
    }
    return config;
  },
  (error) => Promise.reject(error)
);

let isForcingLogout = false;

api.interceptors.response.use(
  (response) => response,
  async (error) => {
    const status = error.response?.status;
    const message = error.response?.data?.message;
    const authStore = useAuthStore();

    if (
      status === 401 &&
      authStore.token &&
      (message === 'User is blocked' ||
        message === 'Not authorized, user not found' ||
        message === 'Session has been terminated') &&
      !isForcingLogout
    ) {
      isForcingLogout = true;
      try {
        authStore.logout();
        const [{ default: router }, { useNotificationStore }, { useUIStore }] = await Promise.all([
          import('../router'),
          import('../stores/notification'),
          import('../stores/ui'),
        ]);
        useNotificationStore().closeSSE();
        const isBlocked = message === 'User is blocked';
        const isTerminated = message === 'Session has been terminated';
        useUIStore().toast(
          isBlocked
            ? 'Your account has been blocked by an administrator.'
            : isTerminated
              ? 'This session was terminated from another device.'
              : 'Your account is no longer active.',
          'error'
        );
        await router.push({
          path: '/login',
          query: isBlocked ? { blocked: 'true' } : isTerminated ? {} : { deleted: 'true' },
        });
      } finally {
        setTimeout(() => {
          isForcingLogout = false;
        }, 1000);
      }
    }

    return Promise.reject(error);
  }
);

export default api;
