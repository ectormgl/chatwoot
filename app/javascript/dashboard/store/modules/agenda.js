import AgendaAPI from '../../api/agenda';
import { format, addDays, startOfWeek } from 'date-fns';

const state = {
  events: [],
  filters: {
    professionals: [],
    services: [],
  },
  selectedDate: new Date(),
  viewType: 'week', // 'day' | 'week' | 'month'
  selectedProfessional: null,
  selectedService: null,
  isLoading: false,
  isSaving: false,
  isConfigured: false,
  error: null,
  saveError: null,
};

const getters = {
  getEvents: s => s.events,
  isSaving: s => s.isSaving,
  getSaveError: s => s.saveError,
  getEventsByDate: s => date => {
    const dateStr = format(date, 'yyyy-MM-dd');
    return s.events.filter(event => {
      if (!event.start_time) return false;
      const eventDate = event.start_time.split('T')[0];
      return eventDate === dateStr;
    });
  },
  getProfessionals: s => s.filters.professionals,
  getServices: s => s.filters.services,
  isLoading: s => s.isLoading,
  isConfigured: s => s.isConfigured,
  getViewType: s => s.viewType,
  getSelectedDate: s => s.selectedDate,
  getWeekDays: s => {
    const start = startOfWeek(s.selectedDate, { weekStartsOn: 0 });
    return Array.from({ length: 7 }, (_, i) => addDays(start, i));
  },
};

const actions = {
  async fetchEvents({ commit, state: s }) {
    commit('SET_LOADING', true);
    commit('SET_ERROR', null);

    try {
      const response = await AgendaAPI.getEvents({
        date: format(s.selectedDate, 'yyyy-MM-dd'),
        view: s.viewType,
        professional: s.selectedProfessional,
        service: s.selectedService,
      });

      commit('SET_CONFIGURED', response.data.configured);
      commit('SET_EVENTS', response.data.events || []);
      commit('SET_FILTERS', response.data.filters || { professionals: [], services: [] });

      if (response.data.error) {
        commit('SET_ERROR', response.data.error);
      }
    } catch (error) {
      commit('SET_ERROR', error.message || 'Failed to fetch events');
      commit('SET_EVENTS', []);
    } finally {
      commit('SET_LOADING', false);
    }
  },

  async fetchConfig({ commit }) {
    try {
      const response = await AgendaAPI.getConfig();
      commit('SET_CONFIGURED', response.data.configured);
    } catch {
      commit('SET_CONFIGURED', false);
    }
  },

  setViewType({ commit, dispatch }, viewType) {
    commit('SET_VIEW_TYPE', viewType);
    dispatch('fetchEvents');
  },

  setSelectedDate({ commit, dispatch }, date) {
    commit('SET_SELECTED_DATE', date);
    dispatch('fetchEvents');
  },

  navigatePrevious({ commit, dispatch, state: s }) {
    const current = s.selectedDate;
    let newDate;

    if (s.viewType === 'day') {
      newDate = addDays(current, -1);
    } else if (s.viewType === 'month') {
      newDate = new Date(current.getFullYear(), current.getMonth() - 1, 1);
    } else {
      newDate = addDays(current, -7);
    }

    commit('SET_SELECTED_DATE', newDate);
    dispatch('fetchEvents');
  },

  navigateNext({ commit, dispatch, state: s }) {
    const current = s.selectedDate;
    let newDate;

    if (s.viewType === 'day') {
      newDate = addDays(current, 1);
    } else if (s.viewType === 'month') {
      newDate = new Date(current.getFullYear(), current.getMonth() + 1, 1);
    } else {
      newDate = addDays(current, 7);
    }

    commit('SET_SELECTED_DATE', newDate);
    dispatch('fetchEvents');
  },

  goToToday({ commit, dispatch }) {
    commit('SET_SELECTED_DATE', new Date());
    dispatch('fetchEvents');
  },

  setFilter({ commit, dispatch }, { type, value }) {
    if (type === 'professional') {
      commit('SET_PROFESSIONAL_FILTER', value);
    } else if (type === 'service') {
      commit('SET_SERVICE_FILTER', value);
    }
    dispatch('fetchEvents');
  },

  clearFilters({ commit, dispatch }) {
    commit('SET_PROFESSIONAL_FILTER', null);
    commit('SET_SERVICE_FILTER', null);
    dispatch('fetchEvents');
  },

  async createEvent({ commit, dispatch }, eventData) {
    commit('SET_SAVING', true);
    commit('SET_SAVE_ERROR', null);
    try {
      await AgendaAPI.createEvent(eventData);
      await dispatch('fetchEvents');
      return { success: true };
    } catch (error) {
      const msg =
        error.response?.data?.error || error.message || 'Failed to create event';
      commit('SET_SAVE_ERROR', msg);
      return { success: false, error: msg };
    } finally {
      commit('SET_SAVING', false);
    }
  },

  async updateEvent({ commit, dispatch }, { id, ...eventData }) {
    commit('SET_SAVING', true);
    commit('SET_SAVE_ERROR', null);
    try {
      await AgendaAPI.updateEvent(id, eventData);
      await dispatch('fetchEvents');
      return { success: true };
    } catch (error) {
      const msg =
        error.response?.data?.error || error.message || 'Failed to update event';
      commit('SET_SAVE_ERROR', msg);
      return { success: false, error: msg };
    } finally {
      commit('SET_SAVING', false);
    }
  },

  async deleteEvent({ commit, dispatch }, id) {
    commit('SET_SAVING', true);
    commit('SET_SAVE_ERROR', null);
    try {
      await AgendaAPI.deleteEvent(id);
      await dispatch('fetchEvents');
      return { success: true };
    } catch (error) {
      const msg =
        error.response?.data?.error || error.message || 'Failed to delete event';
      commit('SET_SAVE_ERROR', msg);
      return { success: false, error: msg };
    } finally {
      commit('SET_SAVING', false);
    }
  },
};

const mutations = {
  SET_EVENTS(s, events) {
    s.events = events;
  },
  SET_FILTERS(s, filters) {
    s.filters = filters;
  },
  SET_LOADING(s, isLoading) {
    s.isLoading = isLoading;
  },
  SET_CONFIGURED(s, isConfigured) {
    s.isConfigured = isConfigured;
  },
  SET_ERROR(s, error) {
    s.error = error;
  },
  SET_VIEW_TYPE(s, viewType) {
    s.viewType = viewType;
  },
  SET_SELECTED_DATE(s, date) {
    s.selectedDate = date;
  },
  SET_PROFESSIONAL_FILTER(s, professional) {
    s.selectedProfessional = professional;
  },
  SET_SERVICE_FILTER(s, service) {
    s.selectedService = service;
  },
  SET_SAVING(s, isSaving) {
    s.isSaving = isSaving;
  },
  SET_SAVE_ERROR(s, error) {
    s.saveError = error;
  },
};

export default {
  namespaced: true,
  state,
  getters,
  actions,
  mutations,
};
