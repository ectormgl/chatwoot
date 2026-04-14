<script>
import { format } from 'date-fns';
import { ptBR } from 'date-fns/locale';

export default {
  name: 'CalendarHeader',

  props: {
    selectedDate: { type: Date, required: true },
    viewType: { type: String, default: 'week' },
    professionals: { type: Array, default: () => [] },
    services: { type: Array, default: () => [] },
    selectedProfessional: { type: String, default: null },
    selectedService: { type: String, default: null },
  },

  emits: [
    'navigatePrevious',
    'navigateNext',
    'goToday',
    'changeView',
    'filterProfessional',
    'filterService',
    'newEvent',
  ],

  computed: {
    views() {
      return [
        { key: 'day', label: this.$t('AGENDA.DAY') },
        { key: 'week', label: this.$t('AGENDA.WEEK') },
        { key: 'month', label: this.$t('AGENDA.MONTH') },
      ];
    },

    currentPeriodLabel() {
      if (this.viewType === 'day') {
        return format(this.selectedDate, "d 'de' MMMM yyyy", { locale: ptBR });
      }
      if (this.viewType === 'month') {
        return format(this.selectedDate, 'MMMM yyyy', { locale: ptBR });
      }
      return format(this.selectedDate, 'MMMM yyyy', { locale: ptBR });
    },
  },
};
</script>

<template>
  <header
    class="flex flex-wrap items-center justify-between w-full gap-3 px-6 py-4 border-b border-n-weak bg-n-background"
  >
    <div class="flex items-center gap-3">
      <button
        type="button"
        class="inline-flex items-center h-8 px-3 text-sm font-medium transition border rounded-md border-n-weak bg-n-solid-1 text-n-slate-12 hover:bg-n-solid-2"
        @click="$emit('goToday')"
      >
        {{ $t('AGENDA.TODAY') }}
      </button>

      <div
        class="inline-flex items-center overflow-hidden border rounded-md border-n-weak bg-n-solid-1"
      >
        <button
          type="button"
          class="inline-flex items-center justify-center w-8 h-8 transition text-n-slate-11 hover:bg-n-solid-2 hover:text-n-slate-12"
          :aria-label="$t('AGENDA.PREVIOUS')"
          @click="$emit('navigatePrevious')"
        >
          <span class="text-base i-lucide-chevron-left" />
        </button>
        <span class="w-px h-5 bg-n-weak" />
        <button
          type="button"
          class="inline-flex items-center justify-center w-8 h-8 transition text-n-slate-11 hover:bg-n-solid-2 hover:text-n-slate-12"
          :aria-label="$t('AGENDA.NEXT')"
          @click="$emit('navigateNext')"
        >
          <span class="text-base i-lucide-chevron-right" />
        </button>
      </div>

      <h2 class="m-0 text-base font-semibold capitalize text-n-slate-12">
        {{ currentPeriodLabel }}
      </h2>
    </div>

    <div class="flex flex-wrap items-center gap-2">
      <button
        type="button"
        class="inline-flex items-center gap-1.5 h-8 px-3 text-sm font-medium transition rounded-md bg-n-brand text-white hover:bg-n-brand/90"
        @click="$emit('newEvent')"
      >
        <span class="text-sm i-lucide-plus" />
        {{ $t('AGENDA.NEW_EVENT') }}
      </button>

      <select
        v-if="professionals.length"
        :value="selectedProfessional || ''"
        class="h-8 px-2 text-sm border rounded-md border-n-weak bg-n-solid-1 text-n-slate-12 focus:outline-none focus:ring-2 focus:ring-n-brand"
        @change="e => $emit('filterProfessional', e.target.value || null)"
      >
        <option value="">{{ $t('AGENDA.ALL_PROFESSIONALS') }}</option>
        <option v-for="p in professionals" :key="p" :value="p">{{ p }}</option>
      </select>

      <select
        v-if="services.length"
        :value="selectedService || ''"
        class="h-8 px-2 text-sm border rounded-md border-n-weak bg-n-solid-1 text-n-slate-12 focus:outline-none focus:ring-2 focus:ring-n-brand"
        @change="e => $emit('filterService', e.target.value || null)"
      >
        <option value="">{{ $t('AGENDA.ALL_SERVICES') }}</option>
        <option v-for="s in services" :key="s" :value="s">{{ s }}</option>
      </select>

      <div
        class="inline-flex items-center p-0.5 rounded-md bg-n-solid-2 border border-n-weak"
      >
        <button
          v-for="v in views"
          :key="v.key"
          type="button"
          class="h-7 px-3 text-xs font-medium rounded transition"
          :class="
            viewType === v.key
              ? 'bg-n-solid-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="$emit('changeView', v.key)"
        >
          {{ v.label }}
        </button>
      </div>
    </div>
  </header>
</template>
