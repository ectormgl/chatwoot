<script>
import {
  format,
  isToday,
  isSameMonth,
  isSameDay,
  startOfMonth,
  endOfMonth,
  startOfWeek,
  endOfWeek,
  eachDayOfInterval,
} from 'date-fns';
import { ptBR } from 'date-fns/locale';

const EVENT_COLORS = {
  default: 'bg-n-brand/10 text-n-brand border-l-2 border-n-brand',
  1: 'bg-[#a4bdfc]/30 text-[#3949ab] border-l-2 border-[#7986cb]',
  2: 'bg-[#7ae7bf]/30 text-[#1b7e45] border-l-2 border-[#33b679]',
  3: 'bg-[#dbadff]/30 text-[#6a1b9a] border-l-2 border-[#8e24aa]',
  4: 'bg-[#ff887c]/30 text-[#c62828] border-l-2 border-[#e67c73]',
  5: 'bg-[#fbd75b]/40 text-[#795548] border-l-2 border-[#f6bf26]',
  6: 'bg-[#ffb878]/30 text-[#bf360c] border-l-2 border-[#f4511e]',
  7: 'bg-[#46d6db]/30 text-[#00696e] border-l-2 border-[#039be5]',
  8: 'bg-[#e1e1e1]/60 text-[#424242] border-l-2 border-[#616161]',
  9: 'bg-[#5484ed]/30 text-[#1a237e] border-l-2 border-[#3f51b5]',
  10: 'bg-[#51b749]/30 text-[#1b5e20] border-l-2 border-[#0b8043]',
  11: 'bg-[#dc2127]/30 text-[#b71c1c] border-l-2 border-[#d50000]',
};

export default {
  name: 'MonthView',

  props: {
    events: { type: Array, default: () => [] },
    selectedDate: { type: Date, required: true },
  },

  emits: ['eventClick', 'dayClick'],

  computed: {
    dayNames() {
      const start = startOfWeek(new Date(), { weekStartsOn: 0 });
      return Array.from({ length: 7 }, (_, i) => {
        const d = new Date(start);
        d.setDate(d.getDate() + i);
        return format(d, 'EEE', { locale: ptBR });
      });
    },

    calendarDays() {
      const monthStart = startOfMonth(this.selectedDate);
      const monthEnd = endOfMonth(this.selectedDate);
      const calStart = startOfWeek(monthStart, { weekStartsOn: 0 });
      const calEnd = endOfWeek(monthEnd, { weekStartsOn: 0 });

      return eachDayOfInterval({ start: calStart, end: calEnd }).map(date => ({
        date,
        isToday: isToday(date),
        isCurrentMonth: isSameMonth(date, this.selectedDate),
      }));
    },
  },

  methods: {
    formatDayNumber(date) {
      return format(date, 'd');
    },
    isSelected(date) {
      return isSameDay(date, this.selectedDate);
    },
    eventColorClass(event) {
      // Only return Tailwind class when color_id is set and no hex fallback needed
      if (event.color_id != null) return EVENT_COLORS[event.color_id] || EVENT_COLORS.default;
      if (event.background_color) return '';
      return EVENT_COLORS.default;
    },
    eventColorInlineStyle(event) {
      if (event.color_id != null || !event.background_color) return {};
      const hex = event.background_color;
      const r = parseInt(hex.slice(1, 3), 16);
      const g = parseInt(hex.slice(3, 5), 16);
      const b = parseInt(hex.slice(5, 7), 16);
      return {
        backgroundColor: `rgba(${r}, ${g}, ${b}, 0.22)`,
        borderLeftColor: hex,
        color: '#1a1a1a',
      };
    },
    getEventsForDay(date) {
      const dayStr = format(date, 'yyyy-MM-dd');
      return this.events.filter(event => {
        if (!event.start_time) return false;
        return event.start_time.split('T')[0] === dayStr;
      });
    },
  },
};
</script>

<template>
  <div class="flex flex-col w-full h-full min-h-0 overflow-hidden">
    <div class="grid grid-cols-7 border-b border-n-weak bg-n-background">
      <div
        v-for="dayName in dayNames"
        :key="dayName"
        class="py-2 text-[11px] font-medium text-center uppercase tracking-wide text-n-slate-11"
      >
        {{ dayName }}
      </div>
    </div>

    <div class="grid flex-1 grid-cols-7 min-h-0 overflow-y-auto auto-rows-fr">
      <div
        v-for="day in calendarDays"
        :key="day.date.toISOString()"
        class="flex flex-col gap-1 p-2 min-h-[96px] border-b border-l border-n-weak cursor-pointer transition hover:bg-n-solid-2"
        :class="[
          !day.isCurrentMonth ? 'bg-n-solid-2/40' : '',
          isSelected(day.date) ? 'bg-n-brand/5' : '',
        ]"
        @click="$emit('dayClick', day.date)"
      >
        <div class="flex items-center justify-between">
          <span
            class="flex items-center justify-center text-xs font-semibold rounded-full w-6 h-6"
            :class="[
              day.isToday ? 'bg-n-brand text-white' : '',
              !day.isToday && day.isCurrentMonth ? 'text-n-slate-12' : '',
              !day.isCurrentMonth ? 'text-n-slate-9' : '',
            ]"
          >
            {{ formatDayNumber(day.date) }}
          </span>
        </div>

        <div class="flex flex-col gap-1 overflow-hidden">
          <button
            v-for="event in getEventsForDay(day.date).slice(0, 3)"
            :key="event.id"
            type="button"
            class="px-1.5 py-0.5 text-[11px] text-left truncate rounded-sm border-l-2 transition hover:opacity-80"
            :class="eventColorClass(event)"
            :style="eventColorInlineStyle(event)"
            @click.stop="$emit('eventClick', event)"
          >
            {{ event.title }}
          </button>
          <div
            v-if="getEventsForDay(day.date).length > 3"
            class="text-[11px] text-n-slate-10"
          >
            +{{ getEventsForDay(day.date).length - 3 }}
            {{ $t('AGENDA.MORE_EVENTS') }}
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
