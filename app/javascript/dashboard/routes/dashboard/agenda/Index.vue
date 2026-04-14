<script>
import { mapGetters, mapActions } from 'vuex';
import CalendarHeader from '../../../components/widgets/agenda/CalendarHeader.vue';
import WeekView from '../../../components/widgets/agenda/WeekView.vue';
import MonthView from '../../../components/widgets/agenda/MonthView.vue';
import EventDetailModal from '../../../components/widgets/agenda/EventDetailModal.vue';
import EventFormModal from '../../../components/widgets/agenda/EventFormModal.vue';

export default {
  name: 'AgendaView',

  components: {
    CalendarHeader,
    WeekView,
    MonthView,
    EventDetailModal,
    EventFormModal,
  },

  data() {
    return {
      selectedEvent: null,   // EventDetailModal target
      formEvent: null,        // EventFormModal target (null = create, object = edit)
      showForm: false,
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
      'getEventsByDate',
    ]),

    events() { return this.getEvents; },
    professionals() { return this.getProfessionals; },
    services() { return this.getServices; },
    viewType() { return this.getViewType; },
    selectedDate() { return this.getSelectedDate; },
    weekDays() { return this.getWeekDays; },
    selectedProfessional() { return this.$store.state.agenda.selectedProfessional; },
    selectedService() { return this.$store.state.agenda.selectedService; },
    error() { return this.$store.state.agenda.error; },
    eventsForSelectedDay() { return this.getEventsByDate(this.selectedDate); },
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

    openCreateForm() {
      this.formEvent = null;
      this.showForm = true;
    },

    openEditForm(event) {
      // Close detail modal first, then open form with existing event
      this.selectedEvent = null;
      this.formEvent = event;
      this.showForm = true;
    },

    closeForm() {
      this.showForm = false;
      this.formEvent = null;
    },

    onFormSaved() {
      this.closeForm();
    },

    goToDay(date) {
      this.setSelectedDate(date);
      this.setViewType('day');
    },
  },
};
</script>

<template>
  <div class="flex flex-col w-full h-full min-h-0 bg-n-background">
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
      @new-event="openCreateForm"
    />

    <section class="flex-1 min-h-0 overflow-hidden px-4 pb-4">
      <div class="flex flex-col w-full h-full min-h-0 overflow-hidden border rounded-xl border-n-weak bg-n-solid-1">
        <div
          v-if="isLoading"
          class="flex flex-col items-center justify-center flex-1 gap-3 text-n-slate-11"
        >
          <span class="text-3xl i-lucide-loader-circle animate-spin" />
          <p>{{ $t('AGENDA.LOADING') }}</p>
        </div>

        <div
          v-else-if="!isConfigured"
          class="flex flex-col items-center justify-center flex-1 gap-3 px-6 text-center text-n-slate-11"
        >
          <span class="text-5xl i-lucide-calendar-x2 text-n-slate-9" />
          <h3 class="m-0 text-base font-medium text-n-slate-12">
            {{ $t('AGENDA.NOT_CONFIGURED_TITLE') }}
          </h3>
          <p class="max-w-md m-0 text-sm">
            {{ $t('AGENDA.NOT_CONFIGURED_MESSAGE') }}
          </p>
        </div>

        <div
          v-else-if="error"
          class="flex flex-col items-center justify-center flex-1 gap-3 px-6 text-center text-n-slate-11"
        >
          <span class="text-5xl i-lucide-triangle-alert text-n-ruby-9" />
          <h3 class="m-0 text-base font-medium text-n-slate-12">
            {{ $t('AGENDA.ERROR_TITLE') }}
          </h3>
          <p class="max-w-md m-0 text-sm">{{ error }}</p>
          <button
            type="button"
            class="inline-flex items-center h-8 px-4 text-sm font-medium transition border rounded-md cursor-pointer border-n-weak bg-n-solid-1 text-n-slate-12 hover:bg-n-solid-2"
            @click="fetchEvents"
          >
            {{ $t('AGENDA.RETRY') }}
          </button>
        </div>

        <template v-else>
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
          <WeekView
            v-else
            :events="eventsForSelectedDay"
            :week-days="[selectedDate]"
            @event-click="openEventDetail"
          />
        </template>
      </div>
    </section>

    <!-- Event detail (read + edit/delete entry points) -->
    <EventDetailModal
      v-if="selectedEvent"
      :event="selectedEvent"
      @close="closeEventDetail"
      @edit="openEditForm"
    />

    <!-- Create / Edit form -->
    <EventFormModal
      v-if="showForm"
      :event="formEvent"
      @close="closeForm"
      @saved="onFormSaved"
    />
  </div>
</template>
