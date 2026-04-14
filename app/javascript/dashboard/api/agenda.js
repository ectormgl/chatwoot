/* global axios */
import ApiClient from './ApiClient';

class AgendaAPI extends ApiClient {
  constructor() {
    super('agenda', { accountScoped: true });
  }

  getEvents({ date, view = 'week', professional, service } = {}) {
    const params = new URLSearchParams();
    if (date) params.append('date', date);
    if (view) params.append('view', view);
    if (professional) params.append('professional', professional);
    if (service) params.append('service', service);

    return axios.get(`${this.url}?${params.toString()}`);
  }

  getConfig() {
    return axios.get(`${this.url}/integration_config`);
  }

  getEvent(id) {
    return axios.get(`${this.url}/${id}`);
  }

  createEvent(data) {
    return axios.post(this.url, data);
  }

  updateEvent(id, data) {
    return axios.patch(`${this.url}/${id}`, data);
  }

  deleteEvent(id) {
    return axios.delete(`${this.url}/${id}`);
  }
}

export default new AgendaAPI();
