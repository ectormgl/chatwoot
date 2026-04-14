/* global axios */
import ApiClient from './ApiClient';

class GoogleCalendarOAuthClient extends ApiClient {
  constructor() {
    super('google_calendar', { accountScoped: true });
  }

  generateAuthorization() {
    return axios.post(`${this.url}/authorization`);
  }

  status() {
    return axios.get(`${this.baseUrl()}/integrations/google_calendar`);
  }

  disconnect() {
    return axios.delete(`${this.baseUrl()}/integrations/google_calendar`);
  }
}

export default new GoogleCalendarOAuthClient();
