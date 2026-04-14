# Prompt: Implementação de Plugin de Agenda no Chatwoot (Fork)

## Contexto do Projeto

Você é um desenvolvedor sênior especializado em Ruby on Rails e Vue.js. Sua tarefa é implementar um plugin de visualização de agenda integrado ao Google Calendar dentro de um fork do Chatwoot.

### O que é o Chatwoot
Chatwoot é uma plataforma open-source de atendimento ao cliente (alternativa ao Intercom/Zendesk). É construída com:
- **Backend:** Ruby on Rails 7+
- **Frontend:** Vue.js 3 (com Vuex para state management)
- **Database:** PostgreSQL
- **Realtime:** ActionCable (WebSockets)
- **Styling:** Tailwind CSS

### Problema de negócio
O cliente possui agentes de IA que criam agendamentos diretamente no Google Calendar. Os atendentes humanos (estagiários, supervisores) que usam o Chatwoot precisam visualizar esses agendamentos sem sair da plataforma. Atualmente, eles precisam abrir o Google Calendar em outra aba, o que é ineficiente.

### Solução proposta
Criar uma nova seção "Agenda" na sidebar do Chatwoot que exibe os eventos do Google Calendar em modo **read-only** (apenas visualização, sem criar/editar eventos).

### Arquitetura da solução

```
┌─────────────────────────────────────────────────────────────┐
│                    CHATWOOT (Fork)                          │
├─────────────────────────────────────────────────────────────┤
│  Frontend (Vue.js)           │  Backend (Rails)             │
│  ┌─────────────────────┐     │  ┌─────────────────────┐     │
│  │ Sidebar             │     │  │ AgendaController    │     │
│  │  ├─ Conversas       │     │  │  GET /events        │     │
│  │  ├─ Contatos        │     │  │  GET /events/:date  │     │
│  │  └─ 📅 AGENDA (novo)│────►│  └─────────┬──────────┘     │
│  └─────────────────────┘     │            │                 │
│  ┌─────────────────────┐     │  ┌─────────▼──────────┐     │
│  │ AgendaView.vue      │     │  │ GoogleCalendar     │     │
│  │  ├─ FilterBar       │     │  │ Service            │─────┼──► Google Calendar API
│  │  ├─ WeekView        │     │  └────────────────────┘     │
│  │  └─ MonthView       │     │                             │
│  └─────────────────────┘     │                             │
└─────────────────────────────────────────────────────────────┘
```

---

## Especificações técnicas detalhadas

### 1. Estrutura de arquivos a criar

```
chatwoot/
├── app/
│   ├── controllers/api/v1/accounts/
│   │   └── agenda_controller.rb              # Controller da API
│   │
│   ├── services/
│   │   └── integrations/
│   │       └── google_calendar_service.rb    # Service para Google Calendar API
│   │
│   ├── models/
│   │   └── integrations/
│   │       └── google_calendar_credential.rb # Model para OAuth tokens
│   │
│   └── javascript/dashboard/
│       │
│       ├── api/
│       │   └── agenda.js                     # API client para agenda
│       │
│       ├── store/modules/
│       │   └── agenda.js                     # Vuex store para agenda
│       │
│       ├── routes/dashboard/agenda/
│       │   ├── index.vue                     # Container principal
│       │   └── routes.js                     # Definição de rotas
│       │
│       └── components/widgets/agenda/
│           ├── CalendarHeader.vue            # Header com navegação e filtros
│           ├── WeekView.vue                  # Visualização semanal
│           ├── MonthView.vue                 # Visualização mensal
│           ├── DayColumn.vue                 # Coluna de um dia (usado no WeekView)
│           ├── EventCard.vue                 # Card de evento individual
│           └── EventDetailModal.vue          # Modal com detalhes do evento
│
├── config/
│   └── routes.rb                             # Adicionar namespace agenda
│
└── db/migrate/
    └── XXXXXX_create_google_calendar_credentials.rb
```

### 2. Arquivos existentes a modificar

```
chatwoot/
├── app/javascript/dashboard/
│   ├── routes/index.js                       # Adicionar rota /agenda
│   ├── components/layout/Sidebar.vue         # Adicionar item "Agenda"
│   └── i18n/locale/pt_BR.json               # Adicionar traduções
│
└── config/
    └── routes.rb                             # Adicionar rotas da API
```

---

## Implementação detalhada

### PARTE 1: Backend (Ruby on Rails)

#### 1.1 Migration para credenciais Google

```ruby
# db/migrate/XXXXXX_create_google_calendar_credentials.rb
class CreateGoogleCalendarCredentials < ActiveRecord::Migration[7.0]
  def change
    create_table :google_calendar_credentials do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.string :calendar_id, null: false
      t.text :access_token_ciphertext
      t.text :refresh_token_ciphertext
      t.datetime :token_expires_at
      t.string :email
      t.jsonb :settings, default: {}
      
      t.timestamps
    end
  end
end
```

#### 1.2 Model para credenciais

```ruby
# app/models/integrations/google_calendar_credential.rb
class Integrations::GoogleCalendarCredential < ApplicationRecord
  belongs_to :account
  
  # Usar lockbox ou attr_encrypted para encriptar tokens
  encrypts :access_token
  encrypts :refresh_token
  
  validates :calendar_id, presence: true
  validates :account_id, uniqueness: true
  
  def token_expired?
    token_expires_at.present? && token_expires_at < Time.current
  end
  
  def credentials_configured?
    access_token.present? && refresh_token.present?
  end
end
```

#### 1.3 Service para Google Calendar API

```ruby
# app/services/integrations/google_calendar_service.rb
require 'google/apis/calendar_v3'
require 'googleauth'

module Integrations
  class GoogleCalendarService
    CALENDAR_SCOPE = Google::Apis::CalendarV3::AUTH_CALENDAR_READONLY
    
    def initialize(account)
      @account = account
      @credential = account.google_calendar_credential
      @calendar = Google::Apis::CalendarV3::CalendarService.new
    end
    
    def configured?
      @credential&.credentials_configured?
    end
    
    def fetch_events(start_date:, end_date:, calendar_id: nil)
      return { error: 'Google Calendar not configured' } unless configured?
      
      refresh_token_if_needed!
      authorize_client!
      
      calendar_id ||= @credential.calendar_id
      
      events = @calendar.list_events(
        calendar_id,
        time_min: start_date.beginning_of_day.iso8601,
        time_max: end_date.end_of_day.iso8601,
        single_events: true,
        order_by: 'startTime',
        max_results: 500
      )
      
      format_events(events.items)
    rescue Google::Apis::AuthorizationError => e
      handle_auth_error(e)
    rescue Google::Apis::ClientError => e
      { error: e.message, events: [] }
    end
    
    def fetch_events_for_day(date)
      fetch_events(start_date: date, end_date: date)
    end
    
    def fetch_events_for_week(date)
      start_of_week = date.beginning_of_week
      end_of_week = date.end_of_week
      fetch_events(start_date: start_of_week, end_date: end_of_week)
    end
    
    def fetch_events_for_month(date)
      start_of_month = date.beginning_of_month
      end_of_month = date.end_of_month
      fetch_events(start_date: start_of_month, end_date: end_of_month)
    end
    
    private
    
    def authorize_client!
      @calendar.authorization = Google::Auth::UserRefreshCredentials.new(
        client_id: ENV['GOOGLE_OAUTH_CLIENT_ID'],
        client_secret: ENV['GOOGLE_OAUTH_CLIENT_SECRET'],
        refresh_token: @credential.refresh_token,
        access_token: @credential.access_token,
        expires_at: @credential.token_expires_at
      )
    end
    
    def refresh_token_if_needed!
      return unless @credential.token_expired?
      
      auth = Google::Auth::UserRefreshCredentials.new(
        client_id: ENV['GOOGLE_OAUTH_CLIENT_ID'],
        client_secret: ENV['GOOGLE_OAUTH_CLIENT_SECRET'],
        refresh_token: @credential.refresh_token
      )
      
      auth.fetch_access_token!
      
      @credential.update!(
        access_token: auth.access_token,
        token_expires_at: Time.current + auth.expires_in.seconds
      )
    end
    
    def format_events(items)
      {
        events: items.map { |event| format_event(event) },
        error: nil
      }
    end
    
    def format_event(event)
      {
        id: event.id,
        title: event.summary || '(Sem título)',
        description: event.description,
        location: event.location,
        start_time: parse_event_time(event.start),
        end_time: parse_event_time(event.end),
        all_day: event.start&.date.present?,
        status: event.status,
        attendees: format_attendees(event.attendees),
        organizer: event.organizer&.email,
        html_link: event.html_link,
        color_id: event.color_id,
        # Campos customizados para filtro por profissional
        professional: extract_professional(event),
        service: extract_service(event)
      }
    end
    
    def parse_event_time(time_obj)
      return nil unless time_obj
      time_obj.date_time&.iso8601 || time_obj.date
    end
    
    def format_attendees(attendees)
      return [] unless attendees
      attendees.map do |a|
        { email: a.email, name: a.display_name, status: a.response_status }
      end
    end
    
    # Extrair profissional do evento (pode ser de extended properties, título, etc)
    def extract_professional(event)
      # Opção 1: Do título (ex: "[Dr. João] Consulta com paciente")
      if event.summary&.match(/\[([^\]]+)\]/)
        return $1
      end
      
      # Opção 2: De extended properties
      event.extended_properties&.private&.dig('professional')
    end
    
    def extract_service(event)
      # Similar ao professional - extrair do evento
      event.extended_properties&.private&.dig('service')
    end
    
    def handle_auth_error(error)
      Rails.logger.error("Google Calendar Auth Error: #{error.message}")
      { error: 'Authentication failed. Please reconnect Google Calendar.', events: [] }
    end
  end
end
```

#### 1.4 Controller da API

```ruby
# app/controllers/api/v1/accounts/agenda_controller.rb
class Api::V1::Accounts::AgendaController < Api::V1::Accounts::BaseController
  before_action :check_authorization
  
  def index
    service = Integrations::GoogleCalendarService.new(Current.account)
    
    unless service.configured?
      return render json: { 
        configured: false, 
        error: 'Google Calendar not configured',
        events: [] 
      }, status: :ok
    end
    
    date = parse_date(params[:date])
    view_type = params[:view] || 'week'
    
    result = case view_type
             when 'day'
               service.fetch_events_for_day(date)
             when 'week'
               service.fetch_events_for_week(date)
             when 'month'
               service.fetch_events_for_month(date)
             else
               service.fetch_events_for_week(date)
             end
    
    events = result[:events] || []
    
    # Aplicar filtros se fornecidos
    events = filter_by_professional(events, params[:professional]) if params[:professional].present?
    events = filter_by_service(events, params[:service]) if params[:service].present?
    
    render json: {
      configured: true,
      events: events,
      filters: {
        professionals: extract_unique_professionals(result[:events] || []),
        services: extract_unique_services(result[:events] || [])
      },
      error: result[:error]
    }
  end
  
  def show
    # Detalhes de um evento específico
    service = Integrations::GoogleCalendarService.new(Current.account)
    # Implementar se necessário
  end
  
  def config
    credential = Current.account.google_calendar_credential
    
    render json: {
      configured: credential&.credentials_configured? || false,
      email: credential&.email,
      calendar_id: credential&.calendar_id
    }
  end
  
  private
  
  def parse_date(date_param)
    Date.parse(date_param)
  rescue
    Date.current
  end
  
  def filter_by_professional(events, professional)
    events.select { |e| e[:professional]&.downcase&.include?(professional.downcase) }
  end
  
  def filter_by_service(events, service)
    events.select { |e| e[:service]&.downcase&.include?(service.downcase) }
  end
  
  def extract_unique_professionals(events)
    events.map { |e| e[:professional] }.compact.uniq.sort
  end
  
  def extract_unique_services(events)
    events.map { |e| e[:service] }.compact.uniq.sort
  end
  
  def check_authorization
    # Verificar se usuário tem permissão para ver agenda
    # Por enquanto, qualquer agente logado pode ver
    authorize :agenda, :index?
  end
end
```

#### 1.5 Rotas

```ruby
# config/routes.rb
# Adicionar dentro do namespace api/v1/accounts

namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [], module: :accounts do
      # ... rotas existentes ...
      
      # NOVO: Rotas da Agenda
      namespace :agenda do
        get '/', to: 'agenda#index'
        get '/config', to: 'agenda#config'
        get '/events/:id', to: 'agenda#show'
      end
    end
  end
end
```

---

### PARTE 2: Frontend (Vue.js)

#### 2.1 API Client

```javascript
// app/javascript/dashboard/api/agenda.js
import ApiClient from './ApiClient';

class AgendaAPI extends ApiClient {
  constructor() {
    super('agenda', { accountScoped: true });
  }

  getEvents({ date, view = 'week', professional, service }) {
    const params = new URLSearchParams();
    if (date) params.append('date', date);
    if (view) params.append('view', view);
    if (professional) params.append('professional', professional);
    if (service) params.append('service', service);
    
    return axios.get(`${this.url}?${params.toString()}`);
  }

  getConfig() {
    return axios.get(`${this.url}/config`);
  }

  getEvent(eventId) {
    return axios.get(`${this.url}/events/${eventId}`);
  }
}

export default new AgendaAPI();
```

#### 2.2 Vuex Store

```javascript
// app/javascript/dashboard/store/modules/agenda.js
import AgendaAPI from '../../api/agenda';
import { format, startOfWeek, endOfWeek, startOfMonth, endOfMonth, addDays } from 'date-fns';

const state = {
  events: [],
  filters: {
    professionals: [],
    services: [],
  },
  selectedDate: new Date(),
  viewType: 'week', // 'day', 'week', 'month'
  selectedProfessional: null,
  selectedService: null,
  isLoading: false,
  isConfigured: false,
  error: null,
};

const getters = {
  getEvents: (state) => state.events,
  getEventsByDate: (state) => (date) => {
    const dateStr = format(date, 'yyyy-MM-dd');
    return state.events.filter(event => {
      const eventDate = event.start_time?.split('T')[0];
      return eventDate === dateStr;
    });
  },
  getProfessionals: (state) => state.filters.professionals,
  getServices: (state) => state.filters.services,
  isLoading: (state) => state.isLoading,
  isConfigured: (state) => state.isConfigured,
  getViewType: (state) => state.viewType,
  getSelectedDate: (state) => state.selectedDate,
  getWeekDays: (state) => {
    const start = startOfWeek(state.selectedDate, { weekStartsOn: 0 });
    return Array.from({ length: 7 }, (_, i) => addDays(start, i));
  },
};

const actions = {
  async fetchEvents({ commit, state }) {
    commit('SET_LOADING', true);
    commit('SET_ERROR', null);
    
    try {
      const response = await AgendaAPI.getEvents({
        date: format(state.selectedDate, 'yyyy-MM-dd'),
        view: state.viewType,
        professional: state.selectedProfessional,
        service: state.selectedService,
      });
      
      commit('SET_CONFIGURED', response.data.configured);
      commit('SET_EVENTS', response.data.events || []);
      commit('SET_FILTERS', response.data.filters || {});
      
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
    } catch (error) {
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
  
  navigatePrevious({ commit, dispatch, state }) {
    const current = state.selectedDate;
    let newDate;
    
    switch (state.viewType) {
      case 'day':
        newDate = addDays(current, -1);
        break;
      case 'week':
        newDate = addDays(current, -7);
        break;
      case 'month':
        newDate = new Date(current.getFullYear(), current.getMonth() - 1, 1);
        break;
      default:
        newDate = addDays(current, -7);
    }
    
    commit('SET_SELECTED_DATE', newDate);
    dispatch('fetchEvents');
  },
  
  navigateNext({ commit, dispatch, state }) {
    const current = state.selectedDate;
    let newDate;
    
    switch (state.viewType) {
      case 'day':
        newDate = addDays(current, 1);
        break;
      case 'week':
        newDate = addDays(current, 7);
        break;
      case 'month':
        newDate = new Date(current.getFullYear(), current.getMonth() + 1, 1);
        break;
      default:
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
};

const mutations = {
  SET_EVENTS(state, events) {
    state.events = events;
  },
  SET_FILTERS(state, filters) {
    state.filters = filters;
  },
  SET_LOADING(state, isLoading) {
    state.isLoading = isLoading;
  },
  SET_CONFIGURED(state, isConfigured) {
    state.isConfigured = isConfigured;
  },
  SET_ERROR(state, error) {
    state.error = error;
  },
  SET_VIEW_TYPE(state, viewType) {
    state.viewType = viewType;
  },
  SET_SELECTED_DATE(state, date) {
    state.selectedDate = date;
  },
  SET_PROFESSIONAL_FILTER(state, professional) {
    state.selectedProfessional = professional;
  },
  SET_SERVICE_FILTER(state, service) {
    state.selectedService = service;
  },
};

export default {
  namespaced: true,
  state,
  getters,
  actions,
  mutations,
};
```

#### 2.3 Componente principal - AgendaView

```vue
<!-- app/javascript/dashboard/routes/dashboard/agenda/Index.vue -->
<template>
  <div class="agenda-container">
    <!-- Header com navegação e filtros -->
    <CalendarHeader
      :selected-date="selectedDate"
      :view-type="viewType"
      :professionals="professionals"
      :services="services"
      :selected-professional="selectedProfessional"
      :selected-service="selectedService"
      @navigate-previous="navigatePrevious"
      @navigate-next="navigateNext"
      @go-today="goToToday"
      @change-view="setViewType"
      @filter-professional="filterByProfessional"
      @filter-service="filterByService"
      @clear-filters="clearFilters"
    />

    <!-- Estado de loading -->
    <div v-if="isLoading" class="agenda-loading">
      <spinner size="large" />
      <p>{{ $t('AGENDA.LOADING') }}</p>
    </div>

    <!-- Estado não configurado -->
    <div v-else-if="!isConfigured" class="agenda-not-configured">
      <fluent-icon icon="calendar-cancel" size="48" />
      <h3>{{ $t('AGENDA.NOT_CONFIGURED_TITLE') }}</h3>
      <p>{{ $t('AGENDA.NOT_CONFIGURED_MESSAGE') }}</p>
    </div>

    <!-- Estado de erro -->
    <div v-else-if="error" class="agenda-error">
      <fluent-icon icon="error-circle" size="48" />
      <h3>{{ $t('AGENDA.ERROR_TITLE') }}</h3>
      <p>{{ error }}</p>
      <woot-button @click="fetchEvents">
        {{ $t('AGENDA.RETRY') }}
      </woot-button>
    </div>

    <!-- Visualização do calendário -->
    <div v-else class="agenda-content">
      <WeekView
        v-if="viewType === 'week'"
        :events="events"
        :week-days="weekDays"
        @event-click="openEventDetail"
      />
      
      <MonthView
        v-else-if="viewType === 'month'"
        :events="events"
        :selected-date="selectedDate"
        @event-click="openEventDetail"
        @day-click="goToDay"
      />
      
      <DayView
        v-else
        :events="eventsForSelectedDay"
        :selected-date="selectedDate"
        @event-click="openEventDetail"
      />
    </div>

    <!-- Modal de detalhes do evento -->
    <EventDetailModal
      v-if="selectedEvent"
      :event="selectedEvent"
      @close="closeEventDetail"
    />
  </div>
</template>

<script>
import { mapGetters, mapActions } from 'vuex';
import CalendarHeader from '../../../components/widgets/agenda/CalendarHeader.vue';
import WeekView from '../../../components/widgets/agenda/WeekView.vue';
import MonthView from '../../../components/widgets/agenda/MonthView.vue';
import DayView from '../../../components/widgets/agenda/DayView.vue';
import EventDetailModal from '../../../components/widgets/agenda/EventDetailModal.vue';
import Spinner from 'shared/components/Spinner.vue';

export default {
  name: 'AgendaView',
  
  components: {
    CalendarHeader,
    WeekView,
    MonthView,
    DayView,
    EventDetailModal,
    Spinner,
  },
  
  data() {
    return {
      selectedEvent: null,
    };
  },
  
  computed: {
    ...mapGetters('agenda', [
      'getEvents',
      'getProfessionals',
      'getServices',
      'isLoading',
      'isConfigured',
      'getViewType',
      'getSelectedDate',
      'getWeekDays',
    ]),
    
    events() {
      return this.getEvents;
    },
    
    professionals() {
      return this.getProfessionals;
    },
    
    services() {
      return this.getServices;
    },
    
    viewType() {
      return this.getViewType;
    },
    
    selectedDate() {
      return this.getSelectedDate;
    },
    
    weekDays() {
      return this.getWeekDays;
    },
    
    selectedProfessional() {
      return this.$store.state.agenda.selectedProfessional;
    },
    
    selectedService() {
      return this.$store.state.agenda.selectedService;
    },
    
    error() {
      return this.$store.state.agenda.error;
    },
    
    eventsForSelectedDay() {
      return this.$store.getters['agenda/getEventsByDate'](this.selectedDate);
    },
  },
  
  mounted() {
    this.fetchEvents();
  },
  
  methods: {
    ...mapActions('agenda', [
      'fetchEvents',
      'setViewType',
      'setSelectedDate',
      'navigatePrevious',
      'navigateNext',
      'goToToday',
      'setFilter',
      'clearFilters',
    ]),
    
    filterByProfessional(professional) {
      this.setFilter({ type: 'professional', value: professional });
    },
    
    filterByService(service) {
      this.setFilter({ type: 'service', value: service });
    },
    
    openEventDetail(event) {
      this.selectedEvent = event;
    },
    
    closeEventDetail() {
      this.selectedEvent = null;
    },
    
    goToDay(date) {
      this.setSelectedDate(date);
      this.setViewType('day');
    },
  },
};
</script>

<style lang="scss" scoped>
.agenda-container {
  display: flex;
  flex-direction: column;
  height: 100%;
  background-color: var(--white);
}

.agenda-loading,
.agenda-not-configured,
.agenda-error {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: 100%;
  gap: var(--space-normal);
  color: var(--s-600);
  
  h3 {
    margin: 0;
    color: var(--s-700);
  }
  
  p {
    margin: 0;
    text-align: center;
    max-width: 400px;
  }
}

.agenda-content {
  flex: 1;
  overflow: auto;
  padding: var(--space-normal);
}
</style>
```

#### 2.4 Componente WeekView

```vue
<!-- app/javascript/dashboard/components/widgets/agenda/WeekView.vue -->
<template>
  <div class="week-view">
    <!-- Header com dias da semana -->
    <div class="week-header">
      <div class="time-gutter"></div>
      <div
        v-for="day in weekDays"
        :key="day.toISOString()"
        class="day-header"
        :class="{ 'is-today': isToday(day) }"
      >
        <span class="day-name">{{ formatDayName(day) }}</span>
        <span class="day-number">{{ formatDayNumber(day) }}</span>
      </div>
    </div>

    <!-- Grid de horários -->
    <div class="week-grid">
      <!-- Coluna de horários -->
      <div class="time-gutter">
        <div
          v-for="hour in hours"
          :key="hour"
          class="time-slot"
        >
          {{ formatHour(hour) }}
        </div>
      </div>

      <!-- Colunas dos dias -->
      <div
        v-for="day in weekDays"
        :key="day.toISOString()"
        class="day-column"
        :class="{ 'is-today': isToday(day) }"
      >
        <!-- Slots de hora (background) -->
        <div
          v-for="hour in hours"
          :key="hour"
          class="hour-slot"
        ></div>

        <!-- Eventos do dia -->
        <EventCard
          v-for="event in getEventsForDay(day)"
          :key="event.id"
          :event="event"
          :style="getEventStyle(event)"
          @click="$emit('event-click', event)"
        />
      </div>
    </div>
  </div>
</template>

<script>
import { format, isToday, parseISO, differenceInMinutes, startOfDay } from 'date-fns';
import { ptBR } from 'date-fns/locale';
import EventCard from './EventCard.vue';

export default {
  name: 'WeekView',
  
  components: {
    EventCard,
  },
  
  props: {
    events: {
      type: Array,
      default: () => [],
    },
    weekDays: {
      type: Array,
      required: true,
    },
  },
  
  emits: ['event-click'],
  
  data() {
    return {
      hours: Array.from({ length: 24 }, (_, i) => i),
      hourHeight: 60, // pixels por hora
    };
  },
  
  methods: {
    isToday(date) {
      return isToday(date);
    },
    
    formatDayName(date) {
      return format(date, 'EEE', { locale: ptBR });
    },
    
    formatDayNumber(date) {
      return format(date, 'd');
    },
    
    formatHour(hour) {
      return `${hour.toString().padStart(2, '0')}:00`;
    },
    
    getEventsForDay(day) {
      const dayStr = format(day, 'yyyy-MM-dd');
      return this.events.filter(event => {
        if (!event.start_time) return false;
        const eventDate = event.start_time.split('T')[0];
        return eventDate === dayStr;
      });
    },
    
    getEventStyle(event) {
      if (!event.start_time || event.all_day) {
        return {
          top: '0px',
          height: '30px',
        };
      }
      
      const startTime = parseISO(event.start_time);
      const endTime = event.end_time ? parseISO(event.end_time) : startTime;
      
      const startMinutes = startTime.getHours() * 60 + startTime.getMinutes();
      const duration = differenceInMinutes(endTime, startTime) || 60;
      
      const top = (startMinutes / 60) * this.hourHeight;
      const height = Math.max((duration / 60) * this.hourHeight, 30);
      
      return {
        top: `${top}px`,
        height: `${height}px`,
      };
    },
  },
};
</script>

<style lang="scss" scoped>
.week-view {
  display: flex;
  flex-direction: column;
  height: 100%;
  border: 1px solid var(--s-100);
  border-radius: var(--border-radius-medium);
  overflow: hidden;
}

.week-header {
  display: flex;
  border-bottom: 1px solid var(--s-100);
  background-color: var(--s-25);
  
  .time-gutter {
    width: 60px;
    flex-shrink: 0;
  }
  
  .day-header {
    flex: 1;
    display: flex;
    flex-direction: column;
    align-items: center;
    padding: var(--space-small);
    border-left: 1px solid var(--s-100);
    
    &.is-today {
      background-color: var(--w-50);
      
      .day-number {
        background-color: var(--w-500);
        color: var(--white);
        border-radius: 50%;
        width: 28px;
        height: 28px;
        display: flex;
        align-items: center;
        justify-content: center;
      }
    }
    
    .day-name {
      font-size: var(--font-size-mini);
      color: var(--s-500);
      text-transform: uppercase;
    }
    
    .day-number {
      font-size: var(--font-size-medium);
      font-weight: var(--font-weight-medium);
      color: var(--s-800);
    }
  }
}

.week-grid {
  display: flex;
  flex: 1;
  overflow-y: auto;
  
  .time-gutter {
    width: 60px;
    flex-shrink: 0;
    
    .time-slot {
      height: 60px;
      padding: var(--space-micro) var(--space-small);
      font-size: var(--font-size-mini);
      color: var(--s-500);
      text-align: right;
      border-bottom: 1px solid var(--s-50);
    }
  }
  
  .day-column {
    flex: 1;
    position: relative;
    border-left: 1px solid var(--s-100);
    
    &.is-today {
      background-color: var(--w-25);
    }
    
    .hour-slot {
      height: 60px;
      border-bottom: 1px solid var(--s-50);
    }
  }
}
</style>
```

#### 2.5 Componente EventCard

```vue
<!-- app/javascript/dashboard/components/widgets/agenda/EventCard.vue -->
<template>
  <div
    class="event-card"
    :class="[`event-color-${event.color_id || 'default'}`]"
    @click="$emit('click', event)"
  >
    <div class="event-time">
      {{ formatTime(event.start_time) }}
    </div>
    <div class="event-title">
      {{ event.title }}
    </div>
    <div v-if="event.professional" class="event-professional">
      {{ event.professional }}
    </div>
  </div>
</template>

<script>
import { format, parseISO } from 'date-fns';

export default {
  name: 'EventCard',
  
  props: {
    event: {
      type: Object,
      required: true,
    },
  },
  
  emits: ['click'],
  
  methods: {
    formatTime(timeStr) {
      if (!timeStr || !timeStr.includes('T')) return '';
      return format(parseISO(timeStr), 'HH:mm');
    },
  },
};
</script>

<style lang="scss" scoped>
.event-card {
  position: absolute;
  left: 2px;
  right: 2px;
  padding: var(--space-micro) var(--space-smaller);
  border-radius: var(--border-radius-small);
  background-color: var(--w-100);
  border-left: 3px solid var(--w-500);
  cursor: pointer;
  overflow: hidden;
  font-size: var(--font-size-mini);
  transition: box-shadow 0.15s ease;
  
  &:hover {
    box-shadow: var(--shadow-medium);
    z-index: 10;
  }
  
  .event-time {
    font-weight: var(--font-weight-medium);
    color: var(--w-800);
  }
  
  .event-title {
    color: var(--s-800);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }
  
  .event-professional {
    color: var(--s-500);
    font-size: var(--font-size-micro);
  }
  
  // Cores do Google Calendar
  &.event-color-1 { background-color: #a4bdfc; border-left-color: #7986cb; }
  &.event-color-2 { background-color: #7ae7bf; border-left-color: #33b679; }
  &.event-color-3 { background-color: #dbadff; border-left-color: #8e24aa; }
  &.event-color-4 { background-color: #ff887c; border-left-color: #e67c73; }
  &.event-color-5 { background-color: #fbd75b; border-left-color: #f6bf26; }
  &.event-color-6 { background-color: #ffb878; border-left-color: #f4511e; }
  &.event-color-7 { background-color: #46d6db; border-left-color: #039be5; }
  &.event-color-8 { background-color: #e1e1e1; border-left-color: #616161; }
  &.event-color-9 { background-color: #5484ed; border-left-color: #3f51b5; }
  &.event-color-10 { background-color: #51b749; border-left-color: #0b8043; }
  &.event-color-11 { background-color: #dc2127; border-left-color: #d50000; }
}
</style>
```

#### 2.6 Modificação da Sidebar

```javascript
// Adicionar em app/javascript/dashboard/components/layout/sidebarItems/primaryMenu.js
// ou onde estiver definido o menu principal

// Adicionar este item ao array de menu items:
{
  icon: 'calendar',
  label: 'AGENDA',
  key: 'agenda',
  toState: frontendURL(`accounts/${accountId}/agenda`),
  toStateName: 'agenda',
  roles: ['administrator', 'agent'],
}
```

#### 2.7 Rotas do Vue Router

```javascript
// app/javascript/dashboard/routes/dashboard/agenda/routes.js
import { frontendURL } from '../../../helper/URLHelper';

const AgendaView = () => import('./Index.vue');

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/agenda'),
      name: 'agenda',
      component: AgendaView,
      roles: ['administrator', 'agent'],
    },
  ],
};
```

```javascript
// Adicionar em app/javascript/dashboard/routes/index.js
import agendaRoutes from './dashboard/agenda/routes';

// Adicionar agendaRoutes.routes ao array de rotas
```

#### 2.8 Traduções

```json
// Adicionar em app/javascript/dashboard/i18n/locale/pt_BR.json
{
  "AGENDA": {
    "TITLE": "Agenda",
    "LOADING": "Carregando eventos...",
    "NOT_CONFIGURED_TITLE": "Google Calendar não configurado",
    "NOT_CONFIGURED_MESSAGE": "Entre em contato com o administrador para configurar a integração com o Google Calendar.",
    "ERROR_TITLE": "Erro ao carregar agenda",
    "RETRY": "Tentar novamente",
    "TODAY": "Hoje",
    "DAY": "Dia",
    "WEEK": "Semana",
    "MONTH": "Mês",
    "FILTER_PROFESSIONAL": "Filtrar por profissional",
    "FILTER_SERVICE": "Filtrar por serviço",
    "CLEAR_FILTERS": "Limpar filtros",
    "NO_EVENTS": "Nenhum evento encontrado",
    "ALL_PROFESSIONALS": "Todos os profissionais",
    "ALL_SERVICES": "Todos os serviços",
    "EVENT_DETAILS": "Detalhes do evento",
    "LOCATION": "Local",
    "DESCRIPTION": "Descrição",
    "ATTENDEES": "Participantes",
    "ORGANIZER": "Organizador",
    "OPEN_IN_GOOGLE": "Abrir no Google Calendar"
  }
}
```

---

### PARTE 3: Configuração e Setup

#### 3.1 Variáveis de ambiente

```bash
# Adicionar ao .env
GOOGLE_OAUTH_CLIENT_ID=your-client-id.apps.googleusercontent.com
GOOGLE_OAUTH_CLIENT_SECRET=your-client-secret
```

#### 3.2 Gemfile

```ruby
# Adicionar ao Gemfile
gem 'google-apis-calendar_v3', '~> 0.30'
gem 'googleauth', '~> 1.8'
```

---

## Instruções de implementação

### Ordem de execução recomendada

1. **Preparação**
   - Fazer fork do repositório Chatwoot
   - Criar branch `feature/agenda-plugin`
   - Instalar dependências (bundle install, yarn install)

2. **Backend primeiro**
   - Criar migration e rodar `rails db:migrate`
   - Criar Model `GoogleCalendarCredential`
   - Criar Service `GoogleCalendarService`
   - Criar Controller `AgendaController`
   - Adicionar rotas
   - Testar via curl/Postman

3. **Frontend depois**
   - Criar Vuex store
   - Criar API client
   - Criar componentes (começar pelo EventCard, depois WeekView, depois Index)
   - Adicionar item na sidebar
   - Adicionar rotas
   - Testar no browser

4. **Integração**
   - Conectar tudo
   - Testar fluxo completo
   - Ajustar estilos para ficar consistente

5. **Deploy**
   - Criar script de deploy
   - Documentar processo de update

---

## Notas importantes

### Sobre manter o fork atualizado

```bash
# Configuração inicial (uma vez)
git remote add upstream https://github.com/chatwoot/chatwoot.git

# Antes de cada merge de updates
git fetch upstream
git checkout main
git merge upstream/main

# Resolver conflitos apenas em:
# - config/routes.rb (adicionar suas rotas novamente)
# - sidebar component (verificar se estrutura mudou)
# - package.json (verificar dependências)
```

### Arquivos que você CRIA (não conflitam)
- `app/controllers/api/v1/accounts/agenda_controller.rb`
- `app/services/integrations/google_calendar_service.rb`
- `app/models/integrations/google_calendar_credential.rb`
- `app/javascript/dashboard/routes/dashboard/agenda/*`
- `app/javascript/dashboard/components/widgets/agenda/*`
- `app/javascript/dashboard/api/agenda.js`
- `app/javascript/dashboard/store/modules/agenda.js`

### Arquivos que você MODIFICA (podem conflitar)
- `config/routes.rb` - Mínimo, fácil resolver
- `app/javascript/dashboard/routes/index.js` - Uma linha
- `app/javascript/dashboard/i18n/locale/pt_BR.json` - Adicional
- Sidebar component - Verificar a cada update

### Estratégia para minimizar conflitos
- Mantenha modificações em arquivos existentes no MÍNIMO absoluto
- Use hooks e extensões quando possível ao invés de modificar core
- Documente TODAS as modificações em um arquivo CHANGELOG_CUSTOM.md

---

## Checklist de entrega

- [ ] Migration criada e funcionando
- [ ] Model GoogleCalendarCredential com encriptação
- [ ] Service GoogleCalendarService com todos os métodos
- [ ] Controller com endpoints funcionando
- [ ] Rotas configuradas
- [ ] Vuex store completo
- [ ] API client funcionando
- [ ] CalendarHeader com navegação e filtros
- [ ] WeekView renderizando eventos
- [ ] MonthView renderizando eventos
- [ ] DayView renderizando eventos
- [ ] EventCard com estilos
- [ ] EventDetailModal com informações
- [ ] Item na sidebar visível
- [ ] Rotas do Vue configuradas
- [ ] Traduções pt_BR completas
- [ ] Testado em ambiente de desenvolvimento
- [ ] Documentação de deploy criada
