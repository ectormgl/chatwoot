<script>
import { format, isToday, parseISO, differenceInMinutes } from 'date-fns';
import { ptBR } from 'date-fns/locale';
import EventCard from './EventCard.vue';

const HOUR_HEIGHT = 56;
// Brazil is permanently UTC-3 (DST abolished in 2019)
const BRAZIL_OFFSET_MINUTES = -3 * 60;

export default {
  name: 'WeekView',

  components: { EventCard },

  props: {
    events: { type: Array, default: () => [] },
    weekDays: { type: Array, required: true },
  },

  emits: ['eventClick'],

  data() {
    return {
      hours: Array.from({ length: 24 }, (_, i) => i),
      hourHeight: HOUR_HEIGHT,
    };
  },

  computed: {
    gridStyle() {
      const count = this.weekDays.length || 1;
      return {
        gridTemplateColumns: `64px repeat(${count}, minmax(0, 1fr))`,
      };
    },
    bodyHeight() {
      return `${24 * HOUR_HEIGHT}px`;
    },
  },

  mounted() {
    this.$nextTick(() => {
      if (this.$refs.scrollArea) {
        this.$refs.scrollArea.scrollTop = 7 * HOUR_HEIGHT;
      }
    });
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
        return event.start_time.split('T')[0] === dayStr;
      });
    },

    getAllDayEventsForDay(day) {
      return this.getEventsForDay(day).filter(e => e.all_day);
    },

    getTimedEventsForDay(day) {
      return this.getEventsForDay(day).filter(e => !e.all_day);
    },

    // Returns minutes from midnight in Brazil timezone (UTC-3)
    getBrazilMinutes(isoString) {
      const date = parseISO(isoString);
      const utcMinutes = date.getUTCHours() * 60 + date.getUTCMinutes();
      return ((utcMinutes + BRAZIL_OFFSET_MINUTES) + 24 * 60) % (24 * 60);
    },

    getEventStyle(event) {
      if (!event.start_time) {
        return { top: '0px', height: '28px' };
      }
      try {
        const startMinutes = this.getBrazilMinutes(event.start_time);
        const startTime = parseISO(event.start_time);
        const endTime = event.end_time ? parseISO(event.end_time) : startTime;
        const duration = differenceInMinutes(endTime, startTime) || 60;
        const top = (startMinutes / 60) * HOUR_HEIGHT;
        const height = Math.max((duration / 60) * HOUR_HEIGHT, 24);
        return { top: `${top}px`, height: `${height}px` };
      } catch {
        return { top: '0px', height: '28px' };
      }
    },
  },
};
</script>

<template>
  <div class="flex flex-col w-full h-full min-h-0 overflow-hidden">
    <!-- Day headers -->
    <div
      class="grid sticky top-0 z-10 border-b border-n-weak bg-n-background"
      :style="gridStyle"
    >
      <div class="h-14" />
      <div
        v-for="day in weekDays"
        :key="day.toISOString()"
        class="flex flex-col items-center justify-center h-14 gap-0.5 border-l border-n-weak"
        :class="isToday(day) ? 'bg-n-brand/5' : ''"
      >
        <span
          class="text-[11px] font-medium uppercase tracking-wide text-n-slate-11"
        >
          {{ formatDayName(day) }}
        </span>
        <span
          class="flex items-center justify-center text-sm font-semibold rounded-full w-7 h-7"
          :class="isToday(day) ? 'bg-n-brand text-white' : 'text-n-slate-12'"
        >
          {{ formatDayNumber(day) }}
        </span>
      </div>
    </div>

    <!-- All-day strip -->
    <div
      class="grid border-b border-n-weak bg-n-background"
      :style="gridStyle"
    >
      <div class="flex items-start justify-end pr-2 pt-1 min-h-[32px]">
        <span class="text-[10px] text-n-slate-10 leading-none">Todo o dia</span>
      </div>
      <div
        v-for="day in weekDays"
        :key="day.toISOString() + '-allday'"
        class="border-l border-n-weak p-0.5 flex flex-col gap-0.5 min-h-[32px]"
        :class="isToday(day) ? 'bg-n-brand/[0.03]' : ''"
      >
        <EventCard
          v-for="event in getAllDayEventsForDay(day)"
          :key="event.id"
          :event="event"
          :positioned="false"
          @click="$emit('eventClick', event)"
        />
      </div>
    </div>

    <!-- Timed grid -->
    <div
      ref="scrollArea"
      class="flex-1 min-h-0 overflow-y-auto overflow-x-hidden"
    >
      <div class="grid relative" :style="[gridStyle, { height: bodyHeight }]">
        <div class="relative">
          <div
            v-for="hour in hours"
            :key="hour"
            class="flex justify-end pr-2 text-[11px] text-n-slate-10 border-b border-n-slate-3"
            :style="{ height: `${hourHeight}px` }"
          >
            <span class="-translate-y-1.5">{{ formatHour(hour) }}</span>
          </div>
        </div>

        <div
          v-for="day in weekDays"
          :key="day.toISOString()"
          class="relative border-l border-n-weak"
          :class="isToday(day) ? 'bg-n-brand/[0.03]' : ''"
        >
          <div
            v-for="hour in hours"
            :key="hour"
            class="border-b border-n-slate-3"
            :style="{ height: `${hourHeight}px` }"
          />
          <EventCard
            v-for="event in getTimedEventsForDay(day)"
            :key="event.id"
            :event="event"
            :style="getEventStyle(event)"
            @click="$emit('eventClick', event)"
          />
        </div>
      </div>
    </div>
  </div>
</template>
