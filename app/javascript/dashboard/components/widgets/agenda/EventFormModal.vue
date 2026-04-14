<script>
import { format, parseISO } from 'date-fns';

const INPUT_CLASS =
  'w-full h-9 px-3 text-sm border rounded-md border-n-weak bg-n-solid-1 ' +
  'text-n-slate-12 placeholder-n-slate-9 focus:outline-none focus:ring-2 focus:ring-n-brand';

const TEXTAREA_CLASS =
  'w-full px-3 py-2 text-sm border rounded-md border-n-weak bg-n-solid-1 ' +
  'text-n-slate-12 placeholder-n-slate-9 focus:outline-none focus:ring-2 focus:ring-n-brand resize-none';

export default {
  name: 'EventFormModal',

  props: {
    // null = create mode, object = edit mode
    event: { type: Object, default: null },
  },

  emits: ['close', 'saved'],

  data() {
    return {
      form: {
        title: '',
        description: '',
        location: '',
        professional: '',
        service: '',
        all_day: false,
        start_datetime: '',
        end_datetime: '',
        start_date: '',
        end_date: '',
      },
      saving: false,
      error: null,
      INPUT_CLASS,
      TEXTAREA_CLASS,
    };
  },

  computed: {
    isEdit() {
      return !!this.event;
    },
    modalTitle() {
      return this.isEdit
        ? this.$t('AGENDA.EDIT_EVENT')
        : this.$t('AGENDA.NEW_EVENT');
    },
    submitLabel() {
      return this.isEdit
        ? this.$t('AGENDA.UPDATE_EVENT')
        : this.$t('AGENDA.CREATE_EVENT');
    },
  },

  created() {
    this.initForm();
  },

  methods: {
    initForm() {
      const e = this.event;
      if (!e) {
        // Create mode: default start = now (rounded to next half-hour), end = +1h
        const now = new Date();
        now.setSeconds(0, 0);
        now.setMinutes(now.getMinutes() < 30 ? 30 : 0);
        if (now.getMinutes() === 0) now.setHours(now.getHours() + 1);
        const end = new Date(now.getTime() + 60 * 60 * 1000);
        this.form = {
          title: '',
          description: '',
          location: '',
          professional: '',
          service: '',
          all_day: false,
          start_datetime: this.toDatetimeLocal(now.toISOString()),
          end_datetime: this.toDatetimeLocal(end.toISOString()),
          start_date: '',
          end_date: '',
        };
        return;
      }
      this.form = {
        title: e.title || '',
        description: e.description || '',
        location: e.location || '',
        professional: e.professional || '',
        service: e.service || '',
        all_day: e.all_day || false,
        start_datetime: e.all_day ? '' : this.toDatetimeLocal(e.start_time),
        end_datetime: e.all_day ? '' : this.toDatetimeLocal(e.end_time),
        start_date: e.all_day ? (e.start_time || '').split('T')[0] : '',
        end_date: e.all_day ? (e.end_time || '').split('T')[0] : '',
      };
    },

    toDatetimeLocal(iso) {
      if (!iso || !iso.includes('T')) return '';
      try {
        return format(parseISO(iso), "yyyy-MM-dd'T'HH:mm");
      } catch {
        return '';
      }
    },

    buildPayload() {
      const f = this.form;
      const payload = {
        title: f.title.trim(),
        all_day: f.all_day,
      };
      if (f.description) payload.description = f.description;
      if (f.location) payload.location = f.location;
      if (f.professional) payload.professional = f.professional;
      if (f.service) payload.service = f.service;

      if (f.all_day) {
        payload.start_time = f.start_date;
        payload.end_time = f.end_date;
      } else {
        payload.start_time = f.start_datetime
          ? new Date(f.start_datetime).toISOString()
          : undefined;
        payload.end_time = f.end_datetime
          ? new Date(f.end_datetime).toISOString()
          : undefined;
      }
      return payload;
    },

    async submit() {
      this.error = null;

      const payload = this.buildPayload();
      if (!payload.title) {
        this.error = this.$t('AGENDA.ERROR_TITLE_REQUIRED');
        return;
      }

      this.saving = true;
      try {
        let result;
        if (this.isEdit) {
          result = await this.$store.dispatch('agenda/updateEvent', {
            id: this.event.id,
            ...payload,
          });
        } else {
          result = await this.$store.dispatch('agenda/createEvent', payload);
        }

        if (result.success) {
          this.$emit('saved');
        } else {
          this.error = result.error;
        }
      } finally {
        this.saving = false;
      }
    },
  },
};
</script>

<template>
  <woot-modal show :on-close="() => $emit('close')">
    <woot-modal-header :header-title="modalTitle" />

    <form class="flex flex-col gap-4 px-6 py-4" @submit.prevent="submit">
      <!-- Title -->
      <div class="flex flex-col gap-1">
        <label class="text-sm font-medium text-n-slate-12">
          {{ $t('AGENDA.EVENT_TITLE') }}
          <span class="text-n-ruby-11">*</span>
        </label>
        <input
          v-model="form.title"
          type="text"
          :placeholder="$t('AGENDA.EVENT_TITLE')"
          :class="INPUT_CLASS"
          required
          autofocus
        />
      </div>

      <!-- All-day toggle -->
      <label class="inline-flex items-center gap-2 cursor-pointer">
        <input v-model="form.all_day" type="checkbox" class="rounded" />
        <span class="text-sm text-n-slate-12">{{ $t('AGENDA.ALL_DAY') }}</span>
      </label>

      <!-- Start / End -->
      <div class="grid grid-cols-2 gap-3">
        <div class="flex flex-col gap-1">
          <label class="text-sm font-medium text-n-slate-12">
            {{ $t('AGENDA.EVENT_START') }}
            <span class="text-n-ruby-11">*</span>
          </label>
          <input
            v-if="form.all_day"
            v-model="form.start_date"
            type="date"
            :class="INPUT_CLASS"
            required
          />
          <input
            v-else
            v-model="form.start_datetime"
            type="datetime-local"
            :class="INPUT_CLASS"
            required
          />
        </div>
        <div class="flex flex-col gap-1">
          <label class="text-sm font-medium text-n-slate-12">
            {{ $t('AGENDA.EVENT_END') }}
            <span class="text-n-ruby-11">*</span>
          </label>
          <input
            v-if="form.all_day"
            v-model="form.end_date"
            type="date"
            :class="INPUT_CLASS"
            required
          />
          <input
            v-else
            v-model="form.end_datetime"
            type="datetime-local"
            :class="INPUT_CLASS"
            required
          />
        </div>
      </div>

      <!-- Description -->
      <div class="flex flex-col gap-1">
        <label class="text-sm font-medium text-n-slate-12">
          {{ $t('AGENDA.DESCRIPTION') }}
        </label>
        <textarea
          v-model="form.description"
          :placeholder="$t('AGENDA.DESCRIPTION')"
          :class="TEXTAREA_CLASS"
          rows="3"
        />
      </div>

      <!-- Location -->
      <div class="flex flex-col gap-1">
        <label class="text-sm font-medium text-n-slate-12">
          {{ $t('AGENDA.LOCATION') }}
        </label>
        <input
          v-model="form.location"
          type="text"
          :placeholder="$t('AGENDA.LOCATION')"
          :class="INPUT_CLASS"
        />
      </div>

      <!-- Professional / Service (side by side) -->
      <div class="grid grid-cols-2 gap-3">
        <div class="flex flex-col gap-1">
          <label class="text-sm font-medium text-n-slate-12">
            {{ $t('AGENDA.PROFESSIONAL') }}
          </label>
          <input
            v-model="form.professional"
            type="text"
            :placeholder="$t('AGENDA.PROFESSIONAL')"
            :class="INPUT_CLASS"
          />
        </div>
        <div class="flex flex-col gap-1">
          <label class="text-sm font-medium text-n-slate-12">
            {{ $t('AGENDA.SERVICE') }}
          </label>
          <input
            v-model="form.service"
            type="text"
            :placeholder="$t('AGENDA.SERVICE')"
            :class="INPUT_CLASS"
          />
        </div>
      </div>

      <!-- Error -->
      <p v-if="error" class="m-0 text-sm text-n-ruby-11">{{ error }}</p>

      <!-- Footer actions -->
      <div
        class="flex items-center justify-end gap-2 pt-3 border-t border-n-weak"
      >
        <button
          type="button"
          class="inline-flex items-center justify-center h-8 px-4 text-sm font-medium transition border rounded-md cursor-pointer border-n-weak bg-n-solid-1 text-n-slate-12 hover:bg-n-solid-2"
          @click="$emit('close')"
        >
          {{ $t('AGENDA.CANCEL') }}
        </button>
        <button
          type="submit"
          class="inline-flex items-center justify-center h-8 px-4 text-sm font-medium text-white transition rounded-md cursor-pointer bg-n-brand hover:opacity-90 disabled:opacity-50"
          :disabled="saving"
        >
          <span v-if="saving" class="text-sm i-lucide-loader-circle animate-spin mr-1.5" />
          {{ submitLabel }}
        </button>
      </div>
    </form>
  </woot-modal>
</template>
