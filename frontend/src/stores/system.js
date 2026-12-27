import { defineStore } from 'pinia'
import api from '../api/axios'
import router from '../router'
import { useAuthStore } from './auth'
import { useCategoryStore } from './category'
import { useNotificationStore } from './notification'
import { useUIStore } from './ui'

export const useSystemStore = defineStore('system', {
  state: () => ({
    sseConnection: null,
    sessionSyncTimer: null,
    knownSessionIds: null,
    notifiedSessionIds: new Set(),
    config: null,
    configLoading: false,
    configError: null,
  }),
  actions: {
    async fetchConfig() {
      this.configLoading = true;
      this.configError = null;
      try {
        const { data } = await api.get('/system/config');
        this.config = data;
      } catch (error) {
        this.configError = error.response?.data?.message || 'Failed to load system config';
        console.error(this.configError);
      } finally {
        this.configLoading = false;
      }
    },
    async updateConfig(newConfig) {
      this.configLoading = true;
      this.configError = null;
      try {
        const { data } = await api.put('/system/config', newConfig);
        this.config = data;
        return data;
      } catch (error) {
        this.configError = error.response?.data?.message || 'Failed to update system config';
        console.error(this.configError);
        throw error;
      } finally {
        this.configLoading = false;
      }
    },
    initSSE() {
      this.startSessionSync();
      if (this.sseConnection) return; // already connected

      const baseURL = api.defaults.baseURL || import.meta.env.VITE_API_URL || '/api';
      this.sseConnection = new EventSource(`${baseURL}/system/stream`);

      this.sseConnection.addEventListener('category_updated', () => {
        const categoryStore = useCategoryStore()
        categoryStore.fetchCategories()
      });

      this.sseConnection.addEventListener('product_updated', (event) => {
        try {
          const data = JSON.parse(event.data);
          window.dispatchEvent(new CustomEvent('system:product_updated', { detail: data }));
        } catch(e) {}
      });

      this.sseConnection.addEventListener('order_updated', (event) => {
        try {
          const data = JSON.parse(event.data);
          window.dispatchEvent(new CustomEvent('system:order_updated', { detail: data }));
        } catch(e) {}
      });

      this.sseConnection.addEventListener('shipping_updated', (event) => {
        try {
          const data = JSON.parse(event.data);
          window.dispatchEvent(new CustomEvent('system:shipping_updated', { detail: data }));
        } catch(e) {}
      });

      this.sseConnection.addEventListener('user_blocked', (event) => {
        try {
          const data = JSON.parse(event.data);
          const authStore = useAuthStore()
          const currentUserId = authStore.user?._id || authStore.user?.id;

          if (currentUserId && String(currentUserId) === String(data._id) && data.isBlocked) {
            authStore.logout()
            useNotificationStore().closeSSE()
            useUIStore().toast('Your account has been blocked by an administrator.', 'error')
            router.push({ path: '/login', query: { blocked: 'true' } })
          }
          window.dispatchEvent(new CustomEvent('system:user_updated', { detail: data }));
        } catch (e) {
          console.error('Error parsing user_blocked event', e);
        }
      });

      this.sseConnection.addEventListener('user_deleted', (event) => {
        try {
          const data = JSON.parse(event.data);
          const authStore = useAuthStore();
          const currentUserId = authStore.user?._id || authStore.user?.id;
          if (currentUserId && String(currentUserId) === String(data._id)) {
            authStore.logout();
            useNotificationStore().closeSSE();
            useUIStore().toast('Your account has been removed.', 'error');
            router.push({ path: '/login', query: { deleted: 'true' } });
          }
          window.dispatchEvent(new CustomEvent('system:user_deleted', { detail: data }));
        } catch(e) {}
      });

      this.sseConnection.addEventListener('user_updated', (event) => {
        try {
          const data = JSON.parse(event.data);
          const authStore = useAuthStore();
          if (authStore.user && authStore.user._id === data._id) {
            authStore.setCredentials({ ...authStore.user, ...data });
          }
          window.dispatchEvent(new CustomEvent('system:user_updated', { detail: data }));
        } catch(e) {}
      });

      this.sseConnection.addEventListener('config_updated', (event) => {
        try {
          const data = JSON.parse(event.data);
          this.config = data;
        } catch(e) {}
      });

      const parseJwtPayload = (token) => {
        try {
          const base64Url = token.split('.')[1];
          const base64 = base64Url.replace(/-/g, '+').replace(/_/g, '/');
          const padded = base64 + '='.repeat((4 - (base64.length % 4)) % 4);
          return JSON.parse(atob(padded));
        } catch (_) {
          return null;
        }
      };

      this.sseConnection.addEventListener('session_created', (event) => {
        try {
          const data = JSON.parse(event.data);
          const authStore = useAuthStore();
          if (!authStore.token) return;
          const payload = parseJwtPayload(authStore.token);
          const currentUserId = authStore.user?._id || authStore.user?.id || payload?.id;
          if (!currentUserId || String(currentUserId) !== String(data.userId)) {
            return;
          }
          const currentSid = payload?.sid || null;

          if (data.session && (!currentSid || String(data.session._id) !== String(currentSid))) {
            this.notifiedSessionIds.add(data.session._id);
            if (this.knownSessionIds) this.knownSessionIds.add(data.session._id);
            window.dispatchEvent(new CustomEvent('system:session_created', { detail: data }));
          }
        } catch (e) {}
      });

      this.sseConnection.addEventListener('session_terminated', (event) => {
        try {
          const data = JSON.parse(event.data);
          const authStore = useAuthStore();
          if (!authStore.token) return;
          const payload = parseJwtPayload(authStore.token);
          const currentUserId = authStore.user?._id || authStore.user?.id || payload?.id;
          if (!currentUserId || String(currentUserId) !== String(data.userId)) {
            return;
          }
          const currentSid = payload?.sid || null;

          const shouldLogout =
            (data.sessionId && currentSid && String(data.sessionId) === String(currentSid)) ||
            (data.exceptSessionId !== undefined &&
              (!currentSid || String(data.exceptSessionId) !== String(currentSid)));

          if (shouldLogout) {
            authStore.logout();
            useNotificationStore().closeSSE();
            useUIStore().toast('Your session was terminated from another device.', 'error');
            router.push('/login');
          } else {
            window.dispatchEvent(new CustomEvent('system:session_terminated', { detail: data }));
          }
        } catch (e) {}
      });

      this.sseConnection.onerror = (error) => {
        console.error('System SSE Error:', error);
        this.sseConnection.close();
        this.sseConnection = null;
        // Reconnect after 5 seconds
        setTimeout(() => {
          this.initSSE();
        }, 5000);
      };
    },
    startSessionSync() {
      if (this.sessionSyncTimer) return;
      const sync = async () => {
        const authStore = useAuthStore();
        if (!authStore.token) {
          this.knownSessionIds = null;
          return;
        }
        try {
          const { data } = await api.get('/users/sessions');
          if (data.refreshedToken && authStore.user) {
            authStore.setCredentials({ ...authStore.user, token: data.refreshedToken });
          }
          const list = data.sessions || [];
          const ids = new Set(list.map((s) => s._id));
          if (this.knownSessionIds) {
            let hasNewOtherSession = false;
            for (const s of list) {
              if (!this.knownSessionIds.has(s._id) && !s.isCurrent && !this.notifiedSessionIds.has(s._id)) {
                this.notifiedSessionIds.add(s._id);
                hasNewOtherSession = true;
              }
            }
            if (hasNewOtherSession) {
              const notifStore = useNotificationStore();
              if (!notifStore.sseConnection) {
                notifStore.fetchNotifications();
                useUIStore().toast('New sign-in detected on your account.', 'info');
              }
            }
          }
          this.knownSessionIds = ids;
          window.dispatchEvent(new CustomEvent('system:sessions_synced', { detail: list }));
        } catch (_) {}
      };
      this.sessionSyncTimer = setInterval(sync, 4000);
    },
    closeSSE() {
      if (this.sseConnection) {
        this.sseConnection.close();
        this.sseConnection = null;
      }
      if (this.sessionSyncTimer) {
        clearInterval(this.sessionSyncTimer);
        this.sessionSyncTimer = null;
      }
    }
  }
})
