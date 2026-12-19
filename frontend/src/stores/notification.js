import { defineStore } from 'pinia';
import api from '../api/axios';
import { useAuthStore } from './auth';
import { useUIStore } from './ui';

export const useNotificationStore = defineStore('notification', {
  state: () => ({
    notifications: [],
    loading: false,
    error: null,
    sseConnection: null,
  }),
  getters: {
    unreadCount: (state) => state.notifications.filter(n => !n.isRead).length,
  },
  actions: {
    initSSE() {
      const authStore = useAuthStore();
      if (!authStore.token || this.sseConnection) return;

      const baseURL = api.defaults.baseURL || '/api';
      this.sseConnection = new EventSource(
        `${baseURL}/notifications/stream?token=${encodeURIComponent(authStore.token)}`
      );

      this.sseConnection.addEventListener('notification_created', (event) => {
        try {
          const doc = JSON.parse(event.data);
          if (!this.notifications.some(n => n._id === doc._id)) {
            this.notifications.unshift(doc);
            const ui = useUIStore();
            ui.toast(`${doc.title}: ${doc.message}`, 'info');
          }
        } catch (_) {}
      });

      this.sseConnection.onerror = () => {
        // EventSource auto-reconnects; keep silent
      };
    },
    closeSSE() {
      if (this.sseConnection) {
        this.sseConnection.close();
        this.sseConnection = null;
      }
    },
    async fetchNotifications() {
      const authStore = useAuthStore();
      if (!authStore.token) return;

      this.loading = true;
      try {
        const { data } = await api.get('/notifications');
        this.notifications = Array.isArray(data) ? data : [];
        this.error = null;
      } catch (error) {
        this.error = error.response && error.response.data.message
          ? error.response.data.message
          : error.message;
      } finally {
        this.loading = false;
      }
    },
    async markAsRead(id) {
      try {
        await api.put(`/notifications/${id}/read`);

        const notification = this.notifications.find(n => n._id === id);
        if (notification) {
          notification.isRead = true;
        }
      } catch (error) {
        console.error('Error marking notification as read', error);
      }
    },
    async markAllAsRead() {
      try {
        await api.put('/notifications/read-all');

        this.notifications.forEach(n => n.isRead = true);
      } catch (error) {
        console.error('Error marking all notifications as read', error);
      }
    }
  },
});
