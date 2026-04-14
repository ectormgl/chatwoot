<script>
import { format, parseISO } from 'date-fns';
import { ptBR } from 'date-fns/locale';

export default {
  name: 'EventDetailModal',

  props: {
    event: { type: Object, required: true },
  },

  emits: ['close', 'edit', 'delete'],

  data() {
    return {
      confirmingDelete: false,
      deleting: false,
      deleteError: null,
    };
  },

  methods: {
    async confirmDelete() {
      this.deleting = true;
      this.deleteError = null;
      try {
        const result = await this.$store.dispatch(
          'agenda/deleteEvent',
          this.event.id
        );
        if (result.success) {
          this.$emit('close');
        } else {
          this.deleteError = result.error;
          this.confirmingDelete = false;
        }
      } finally {
        this.deleting = false;
      }
    },
    formatDateTime(timeStr) {
      if (!timeStr) return '';
      if (!timeStr.includes('T')) {
        try {
          return format(parseISO(timeStr), 'dd/MM/yyyy', { locale: ptBR });
        } catch {
          return timeStr;
        }
      }
      try {
        return format(parseISO(timeStr), "dd/MM/yyyy 'às' HH:mm", {
          locale: ptBR,
        });
      } catch {
        return timeStr;
      }
    },

    statusClass(status) {
      const map = {
        accepted: 'bg-n-teal-3 text-n-teal-11',
        declined: 'bg-n-ruby-3 text-n-ruby-11',
        tentative: 'bg-n-amber-3 text-n-amber-11',
        needsAction: 'bg-n-slate-3 text-n-slate-11',
      };
      return map[status] || 'bg-n-slate-3 text-n-slate-11';
    },
  },
};
</script>

<template>
  <woot-modal show :on-close="() => $emit('close')">
    <woot-modal-header :header-title="$t('AGENDA.EVENT_DETAILS')" />

    <div class="flex flex-col gap-4 px-6 py-4">
      <h3 class="m-0 text-lg font-semibold text-n-slate-12">
        {{ event.title }}
      </h3>

      <div class="flex items-center gap-2 text-sm text-n-slate-11">
        <span class="text-base i-lucide-clock" />
        <span>{{ formatDateTime(event.start_time) }}</span>
        <span v-if="event.end_time">
          &nbsp;&ndash;&nbsp;{{ formatDateTime(event.end_time) }}
        </span>
      </div>

      <div
        v-if="event.location"
        class="flex items-center gap-2 text-sm text-n-slate-11"
      >
        <span class="text-base i-lucide-map-pin" />
        <span>{{ event.location }}</span>
      </div>

      <div
        v-if="event.organizer"
        class="flex items-center gap-2 text-sm text-n-slate-11"
      >
        <span class="text-base i-lucide-user" />
        <span>
          {{ $t('AGENDA.ORGANIZER') }}:
          {{ event.organizer }}
        </span>
      </div>

      <div v-if="event.description" class="flex flex-col gap-1">
        <h4 class="m-0 text-sm font-medium text-n-slate-12">
          {{ $t('AGENDA.DESCRIPTION') }}
        </h4>
        <p class="m-0 text-sm whitespace-pre-wrap text-n-slate-11">
          {{ event.description }}
        </p>
      </div>

      <div
        v-if="event.attendees && event.attendees.length"
        class="flex flex-col gap-2"
      >
        <h4 class="m-0 text-sm font-medium text-n-slate-12">
          {{ $t('AGENDA.ATTENDEES') }}
        </h4>
        <ul class="flex flex-col gap-1 m-0 list-none">
          <li
            v-for="attendee in event.attendees"
            :key="attendee.email"
            class="flex items-center justify-between text-sm text-n-slate-11"
          >
            <span>{{ attendee.name || attendee.email }}</span>
            <span
              class="px-2 py-0.5 text-[11px] rounded"
              :class="statusClass(attendee.status)"
            >
              {{ attendee.status }}
            </span>
          </li>
        </ul>
      </div>

      <div v-if="event.html_link" class="pt-3 border-t border-n-weak">
        <a
          :href="event.html_link"
          target="_blank"
          rel="noopener noreferrer"
          class="inline-flex items-center gap-1.5 text-sm font-medium text-n-brand hover:underline"
        >
          <span class="text-base i-lucide-external-link" />
          {{ $t('AGENDA.OPEN_IN_GOOGLE') }}
        </a>
      </div>

      <!-- Delete confirmation -->
      <div
        v-if="confirmingDelete"
        class="flex flex-col gap-3 p-3 border rounded-lg border-n-ruby-6 bg-n-ruby-2"
      >
        <p class="m-0 text-sm font-medium text-n-ruby-11">
          {{ $t('AGENDA.CONFIRM_DELETE') }}
        </p>
        <p v-if="deleteError" class="m-0 text-xs text-n-ruby-11">
          {{ deleteError }}
        </p>
        <div class="flex gap-2">
          <button
            type="button"
            class="inline-flex items-center justify-center h-7 px-3 text-xs font-medium transition border rounded-md cursor-pointer border-n-weak bg-n-solid-1 text-n-slate-12 hover:bg-n-solid-2"
            @click="confirmingDelete = false"
          >
            {{ $t('AGENDA.CANCEL') }}
          </button>
          <button
            type="button"
            class="inline-flex items-center justify-center h-7 px-3 text-xs font-medium text-white transition rounded-md cursor-pointer bg-n-ruby-9 hover:bg-n-ruby-10 disabled:opacity-50"
            :disabled="deleting"
            @click="confirmDelete"
          >
            <span v-if="deleting" class="text-xs i-lucide-loader-circle animate-spin mr-1" />
            {{ $t('AGENDA.DELETE_EVENT') }}
          </button>
        </div>
      </div>

      <!-- Action buttons -->
      <div class="flex items-center justify-end gap-2 pt-3 border-t border-n-weak">
        <button
          type="button"
          class="inline-flex items-center gap-1.5 h-8 px-3 text-sm font-medium transition border rounded-md cursor-pointer border-n-weak bg-n-solid-1 text-n-slate-12 hover:bg-n-solid-2"
          @click="$emit('edit', event)"
        >
          <span class="text-sm i-lucide-pencil" />
          {{ $t('AGENDA.EDIT_EVENT') }}
        </button>
        <button
          type="button"
          class="inline-flex items-center gap-1.5 h-8 px-3 text-sm font-medium transition border rounded-md cursor-pointer border-n-ruby-6 text-n-ruby-11 hover:bg-n-ruby-3"
          @click="confirmingDelete = true"
        >
          <span class="text-sm i-lucide-trash-2" />
          {{ $t('AGENDA.DELETE_EVENT') }}
        </button>
      </div>
    </div>
  </woot-modal>
</template>
