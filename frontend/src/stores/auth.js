import { defineStore } from 'pinia'
import api from '../api/axios'

export const useAuthStore = defineStore('auth', {
  state: () => ({
    user: JSON.parse(localStorage.getItem('userInfo')) || null,
    token: localStorage.getItem('userToken') || null,
  }),
  getters: {
    isAuthenticated: (state) => !!state.token,
    isAdmin: (state) => state.user && state.user.role === 'admin',
  },
  actions: {
    setCredentials(userData) {
      this.user = userData;
      this.token = userData.token;
      localStorage.setItem('userInfo', JSON.stringify(userData));
      localStorage.setItem('userToken', userData.token);
    },
    async login(email, password) {
      const response = await api.post('/users/login', { email, password })
      if (!response.data?.twoFactorRequired && response.data?.token) {
        this.setCredentials(response.data)
      }
      return response.data
    },
    async verify2FA(userId, token) {
      const response = await api.post('/users/verify-2fa', { userId, token })
      this.setCredentials(response.data)
      return response.data
    },
    async register(name, email, password) {
      const response = await api.post('/users/register', { fullName: name, email, password })
      this.setCredentials(response.data)
      return response.data
    },
    async loginWithGoogle(credential) {
      const response = await api.post('/users/google', { credential })
      if (!response.data?.twoFactorRequired && response.data?.token) {
        this.setCredentials(response.data)
      }
      return response.data
    },
    logout() {
      const currentToken = this.token;
      if (currentToken) {
        api.post('/users/logout', {}, {
          headers: { Authorization: `Bearer ${currentToken}` },
        }).catch(() => {});
      }
      this.user = null;
      this.token = null;
      localStorage.removeItem('userInfo');
      localStorage.removeItem('userToken');
    }
  }
})
